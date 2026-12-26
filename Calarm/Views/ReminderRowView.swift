//
//  ReminderRowView.swift
//  Calarm
//

import SwiftUI

struct ReminderRowView: View {
    @Environment(CategoryStore.self) private var categoryStore
    let reminder: Reminder
    let nextOccurrence: Date?
    /// Apagado en listas que ya son de un solo día (la vista de mes), donde
    /// repetir "hoy" o el día de la semana junto a la hora no aporta nada.
    var showsDay: Bool = true
    /// La cuenta regresiva a la que pertenece; nil en su propio detalle (ya se sabe).
    var countdownTitle: String? = nil
    /// En el detalle de una cuenta regresiva: si les suena a todos los del evento
    /// o solo a esta persona. Nil en las demás listas.
    var isForEveryone: Bool? = nil

    private var style: CategoryStyle { categoryStore.style(for: reminder) }

    /// The alarm rings within the next 24h — worth tinting so it stands out.
    private var isSoon: Bool {
        guard let next = nextOccurrence else { return false }
        return next > Date() && next.timeIntervalSinceNow < 60 * 60 * 24
    }

    /// No occurrence left: a one-off whose date already passed. It can never ring
    /// again, so the row says so instead of showing a switch that implies it will.
    private var isExpired: Bool { nextOccurrence == nil }

    var body: some View {
        HStack(spacing: DS.Spacing.md) {
            avatar

            VStack(alignment: .leading, spacing: 3) {
                Text(reminder.title)
                    .font(.headline)
                    .lineLimit(1)

                // The time is the line that matters most, so it gets the weight
                // (and the category tint when the alarm is about to ring); the
                // day sits next to it as quieter context.
                if let next = nextOccurrence {
                    HStack(spacing: DS.Spacing.xs) {
                        Text(next, format: .dateTime.hour().minute())
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(isSoon ? style.color : .primary)
                        if showsDay {
                            Text(dayLabel(for: next))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                } else {
                    // Expired: show WHEN it was, not the category — the date is the
                    // useful bit when deciding whether to reschedule or delete it.
                    Text(reminder.date, format: .dateTime.day().month(.abbreviated).hour().minute())
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                if hasBadges {
                    badges
                        .padding(.top, 1)
                }
            }

            Spacer(minLength: DS.Spacing.sm)
        }
        // Off (or expired) alarms stay legible but visibly muted — the switch says
        // on/off, so the row doesn't need a second "disabled" icon.
        .opacity(reminder.isEnabled && !isExpired ? 1 : 0.45)
        .padding(.vertical, DS.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .animation(DS.Motion.snappy, value: reminder.isEnabled)
        .accessibilityElement(children: .combine)
    }

    private var avatar: some View {
        ReminderIconView(
            iconKind: reminder.iconKind,
            iconValue: reminder.symbolName,
            photoData: reminder.photoData,
            fallbackSymbol: style.iconKind == .symbol ? style.iconValue : "bell.fill",
            tint: style.color,
            size: DS.AvatarSize.md,
            shape: .circle,
            bounceValue: reminder.isEnabled
        )
    }

    private var hasBadges: Bool {
        isExpired
            || reminder.recurrence.isRecurring
            || reminder.isReceivedShare
            || !reminder.additionalSchedules.isEmpty
            || countdownTitle != nil
            || isForEveryone != nil
    }

    /// Recurrence / extra schedules / shared, as one quiet line under the time —
    /// aligned with the title instead of spanning the whole row.
    private var badges: some View {
        WrapLayout(spacing: DS.Spacing.xs, lineSpacing: 4) {
            if isExpired {
                badge(appLocalized("Vencida"), systemImage: "clock.badge.xmark", tint: .secondary)
            }
            if reminder.recurrence.isRecurring {
                badge(reminder.recurrence.localizedSummary, systemImage: "repeat", tint: style.color)
            }
            if !reminder.additionalSchedules.isEmpty {
                // Alarm fires on more than one day/time — surface the count.
                badge("+\(reminder.additionalSchedules.count)", systemImage: "calendar.badge.clock", tint: style.color)
            }
            if let isForEveryone {
                badge(
                    isForEveryone ? appLocalized("Para todos") : appLocalized("Solo para ti"),
                    systemImage: isForEveryone ? "person.2.fill" : "person.fill",
                    tint: .secondary
                )
            } else if reminder.isReceivedShare {
                badge(appLocalized("Compartido"), systemImage: "person.2.fill", tint: .secondary)
            }
            if let countdownTitle {
                // El nombre del evento solo si dice algo más que el de la alarma
                // (al crearla desde él, es el mismo).
                badge(
                    countdownTitle == reminder.title ? appLocalized("Cuenta regresiva") : countdownTitle,
                    systemImage: "hourglass",
                    tint: style.color
                )
            }
        }
    }

    private func badge(_ text: String, systemImage: String, tint: some ShapeStyle) -> some View {
        // Hand-rolled instead of `Label` so the icon hugs its text — Label keeps a
        // wide icon column, which leaves an odd gap at this size.
        HStack(spacing: 3) {
            Image(systemName: systemImage)
                .imageScale(.small)
            Text(text)
                .lineLimit(1)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(tint)
    }

    /// "hoy" / "mañana" / weekday for this week / short date beyond that — the
    /// list is already grouped by day, so this just confirms which one.
    private func dayLabel(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return appLocalized("hoy") }
        if calendar.isDateInTomorrow(date) { return appLocalized("mañana") }
        if date.timeIntervalSinceNow < 60 * 60 * 24 * 7 {
            return date.formatted(.dateTime.weekday(.wide))
        }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
