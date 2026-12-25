//
//  RemindersListView.swift
//  Calarm
//

import StoreKit
import SwiftData
import SwiftUI

struct RemindersListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ReminderScheduler.self) private var reminderScheduler
    @Environment(SharedRemindersService.self) private var sharedService
    @Environment(DelegationService.self) private var delegation
    @Environment(AppSettings.self) private var settings
    @Environment(CategoryStore.self) private var categoryStore
    @Environment(\.requestReview) private var requestReview

    @Query(sort: [SortDescriptor(\Reminder.date)]) private var reminders: [Reminder]
    /// Para la etiqueta ⏳ de las alarmas que pertenecen a una cuenta regresiva.
    @Query private var countdownEvents: [CountdownEvent]

    @State private var showingNewEditor = false
    @State private var editorReminder: Reminder?
    @State private var starterTemplate: AlarmTemplate?
    @State private var filterCategories: Set<ReminderCategory> = []

    var body: some View {
        NavigationStack {
            content
                // Fijo bajo el título: si Calarm no puede programar alarmas no
                // suena ninguna, y hasta ahora eso solo se veía en Ajustes.
                .safeAreaInset(edge: .top, spacing: 0) {
                    AlarmPermissionBanner {
                        await reminderScheduler.syncAlarms(for: reminders)
                    }
                }
                .navigationTitle("Alarmas")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Section {
                                ForEach(ReminderCategory.displayOrder) { category in
                                    Toggle(isOn: Binding(
                                        get: { filterCategories.contains(category) },
                                        set: { isOn in
                                            if isOn { filterCategories.insert(category) }
                                            else { filterCategories.remove(category) }
                                        }
                                    )) {
                                        Label(category.localizedTitle, systemImage: category.defaultSymbol)
                                    }
                                }
                                if !filterCategories.isEmpty {
                                    Button("Limpiar filtros") { filterCategories.removeAll() }
                                }
                            } header: {
                                Text("Filtrar")
                            }
                        } label: {
                            Image(systemName: filterCategories.isEmpty
                                  ? "line.3.horizontal.decrease.circle"
                                  : "line.3.horizontal.decrease.circle.fill")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Haptics.light()
                            showingNewEditor = true
                        } label: {
                            Image(systemName: "plus")
                                .symbolEffect(.bounce, options: .nonRepeating, value: showingNewEditor)
                        }
                    }
                }
                .sheet(isPresented: $showingNewEditor) {
                    ReminderEditorView(editing: nil)
                }
                .sheet(item: $editorReminder) { reminder in
                    ReminderEditorView(editing: reminder)
                }
                .sheet(item: $starterTemplate) { template in
                    ReminderEditorView(template: template)
                }
                .task { await askForReviewIfEarned() }
                // «Nueva alarma» del Centro de control: al llegar la petición o,
                // si la app arrancó con ella, al aparecer la lista.
                .task { openNewEditorIfRequested() }
                .onReceive(NotificationCenter.default.publisher(for: .calarmNewAlarm)) { _ in
                    openNewEditorIfRequested()
                }
                .onReceive(NotificationCenter.default.publisher(for: .calarmOpenReminder)) { note in
                    // Atendida aquí: que no se vuelva a abrir al reaparecer la lista.
                    _ = OpenReminderRequest.consume()
                    guard let id = note.object as? UUID else { return }
                    openEditor(forReminderID: id)
                }
                // Siri, Spotlight o una notificación con la app cerrada: la
                // petición llegó antes que la lista.
                .task {
                    if let id = OpenReminderRequest.consume() {
                        openEditor(forReminderID: id)
                    }
                }
        }
    }

    private func openEditor(forReminderID id: UUID) {
        guard let reminder = reminders.first(where: { $0.id == id }) else { return }
        editorReminder = reminder
    }

    private func openNewEditorIfRequested() {
        guard NewAlarmRequest.consume() else { return }
        editorReminder = nil
        showingNewEditor = true
    }

    /// Asks for an App Store rating on the alarm list, a beat after it appears,
    /// once a couple of alarms have already rung and been stopped. The delay
    /// keeps the system sheet from landing on top of the list drawing itself.
    private func askForReviewIfEarned() async {
        guard ReviewPrompt.shouldAsk(alarmCount: reminders.count) else { return }
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        ReviewPrompt.markAsked()
        requestReview()
    }

    @ViewBuilder
    private var content: some View {
        let visible = filteredReminders
        let shared = sharedWithMeReminders
        if visible.isEmpty && shared.isEmpty && filterCategories.isEmpty {
            StarterAlarmsView(
                onPick: { starterTemplate = $0 },
                onBlank: { showingNewEditor = true }
            )
        } else if visible.isEmpty && shared.isEmpty {
            EmptyStateView(
                systemImage: "bell.badge.fill",
                title: "Sin resultados",
                message: "Ningún recordatorio coincide con tus filtros."
            )
        } else {
            List {
                ForEach(groups(from: visible), id: \.title) { group in
                    Section {
                        ForEach(group.items, id: \.reminder.id) { item in
                            row(for: item.reminder, nextOccurrence: item.nextOccurrence)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        Task { await delete(item.reminder) }
                                    } label: { Label("Borrar", systemImage: "trash") }
                                }
                                .transition(.asymmetric(
                                    insertion: .scale(scale: 0.95).combined(with: .opacity),
                                    removal: .opacity
                                ))
                        }
                    } header: {
                        sectionHeader(title: group.title, count: group.items.count)
                    }
                }
                if !shared.isEmpty {
                    Section {
                        ForEach(shared) { reminder in
                            row(for: reminder, nextOccurrence: nextOccurrence(for: reminder))
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        Task { await delete(reminder) }
                                    } label: { Label("Borrar", systemImage: "trash") }
                                }
                        }
                    } header: {
                        sectionHeader(title: appLocalized("Compartidos conmigo"), count: shared.count, systemImage: "person.2.fill")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .animation(DS.Motion.smooth, value: reminders.count)
            .animation(DS.Motion.smooth, value: filterCategories)
        }
    }

    /// One list row: tap the content to edit, flip the switch to turn the alarm
    /// on/off in place (no swipe action or options screen needed).
    private func row(for reminder: Reminder, nextOccurrence: Date?) -> some View {
        // A one-off whose date passed has no occurrence left, so `isEnabled` (a
        // manual mute flag nothing clears automatically) would still read "on" for
        // an alarm that can never ring. Show it off and locked instead of writing
        // to the model — reschedule it and the switch comes back on its own.
        let isExpired = nextOccurrence == nil

        return HStack(spacing: DS.Spacing.md) {
            Button {
                Haptics.light()
                editorReminder = reminder
            } label: {
                ReminderRowView(reminder: reminder, nextOccurrence: nextOccurrence, countdownTitle: countdownTitle(for: reminder))
            }
            .buttonStyle(.pressable)

            Toggle("", isOn: Binding(
                get: { reminder.isEnabled && !isExpired },
                set: { newValue in Task { await setEnabled(newValue, for: reminder) } }
            ))
            .labelsHidden()
            .disabled(isExpired)
            .tint(categoryStore.style(for: reminder).color)
            .accessibilityLabel(Text(isExpired
                ? appLocalized("Alarma vencida")
                : appLocalized("Alarma activa")))
        }
        .padding(.vertical, 2)
    }

    private func sectionHeader(title: String, count: Int, systemImage: String? = nil) -> some View {
        HStack(spacing: DS.Spacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2)
            }
            Text(title)
            Text("\(count)")
                .font(.caption2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Color.dsFill, in: Capsule())
        }
    }

    private var ownedReminders: [Reminder] {
        reminders.filter { !$0.isReceivedShare }
    }

    private var sharedWithMeReminders: [Reminder] {
        reminders.filter { $0.isReceivedShare }
    }

    private var filteredReminders: [Reminder] {
        guard !filterCategories.isEmpty else { return ownedReminders }
        return ownedReminders.filter { filterCategories.contains($0.category) }
    }

    /// El nombre de la cuenta regresiva a la que pertenece, si existe todavía.
    private func countdownTitle(for reminder: Reminder) -> String? {
        guard let id = CountdownLinkStore.shared.countdownID(for: reminder.id) else { return nil }
        return countdownEvents.first { $0.id == id }?.title
    }

    private func nextOccurrence(for reminder: Reminder) -> Date? {
        // Earliest upcoming occurrence across all of the alarm's schedules.
        reminder.allSchedules
            .compactMap { RecurrenceEngine.nextOccurrences(rule: $0.recurrence, baseDate: $0.date, count: 1).first }
            .min()
    }

    private struct Group {
        let title: String
        let items: [Item]
    }
    private struct Item {
        let reminder: Reminder
        let nextOccurrence: Date?
    }

    private func groups(from reminders: [Reminder]) -> [Group] {
        let calendar = Calendar.current
        let now = Date()
        let endOfWeek = calendar.date(byAdding: .day, value: 7, to: now) ?? now

        var today: [Item] = []
        var tomorrow: [Item] = []
        var thisWeek: [Item] = []
        var later: [Item] = []
        // `allSchedules` always carries the primary schedule, so a nil next
        // occurrence means every schedule is a one-off that already passed.
        var expired: [Item] = []

        for reminder in reminders {
            let next = nextOccurrence(for: reminder)
            let item = Item(reminder: reminder, nextOccurrence: next)
            guard let date = next else {
                expired.append(item)
                continue
            }
            if calendar.isDateInToday(date) { today.append(item) }
            else if calendar.isDateInTomorrow(date) { tomorrow.append(item) }
            else if date <= endOfWeek { thisWeek.append(item) }
            else { later.append(item) }
        }

        var result: [Group] = []
        if !today.isEmpty { result.append(Group(title: appLocalized("Hoy"), items: today)) }
        if !tomorrow.isEmpty { result.append(Group(title: appLocalized("Mañana"), items: tomorrow)) }
        if !thisWeek.isEmpty { result.append(Group(title: appLocalized("Esta semana"), items: thisWeek)) }
        if !later.isEmpty { result.append(Group(title: appLocalized("Más adelante"), items: later)) }
        if !expired.isEmpty { result.append(Group(title: appLocalized("Vencidas"), items: expired)) }
        return result
    }

    private func delete(_ reminder: Reminder) async {
        // If the owner is deleting a shared reminder, also remove it from CloudKit
        // so participants' copies are reconciled away on their next sync/push.
        let wasOwnedShare = !reminder.isReceivedShare
        let id = reminder.id
        // Remember a deleted invitation so the shared-DB scan doesn't re-import it
        // on the next launch while the owner's record still exists (bug: reappears).
        if reminder.isReceivedShare {
            DeletedSharesStore.add(id)
            ShareLeadTimesStore.forget(id)
        }
        await reminderScheduler.cancelAlarms(for: reminder)
        modelContext.delete(reminder)
        try? modelContext.save()
        Haptics.warning()
        if wasOwnedShare {
            await sharedService.deleteSharedRecord(forReminderID: id)
            if settings.delegationEnabled {
                await delegation.deleteZoneRecord(forReminderID: id)
            }
        } else {
            // Drop out of the share too, so the owner's «Personas» list stops
            // showing us as joined. Off the row's removal: it's a few round trips.
            Task { await sharedService.leaveShare(forReminderID: id) }
        }
    }

    private func setEnabled(_ isEnabled: Bool, for reminder: Reminder) async {
        guard reminder.isEnabled != isEnabled else { return }
        withAnimation(DS.Motion.snappy) {
            reminder.isEnabled = isEnabled
        }
        MutedCountdownAlarmsStore.remember(isEnabled: isEnabled, for: reminder)
        reminder.updatedAt = Date()
        try? modelContext.save()
        await reminderScheduler.syncAlarms(for: reminder)
        // Propagate the on/off change to participants if this reminder is shared.
        await sharedService.pushUpdateIfShared(reminder)
        if settings.delegationEnabled, !reminder.isReceivedShare {
            await delegation.pushReminder(reminder)
        }
        Haptics.light()
    }
}
