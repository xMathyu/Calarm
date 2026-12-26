# Calarmi (antes Calarm) — App Store metadata (borrador)

> **Idioma primario de la tienda: Inglés (EE. UU.)** — verificado por API el 2026-09-09
> (`app.primaryLocale = en-US`). Los dos únicos locales son `en-US` y `es-MX`. Esto importa:
> lo que falte en es-MX (capturas, por ejemplo) se hereda de en-US, en inglés.

---

## Cambio de nombre a Calarmi (para 1.0.16, 2026-11-11)

La app pasa a llamarse **Calarmi**: se recuerda y se pronuncia mejor, y Siri ya no la confunde
con «alarm» (con «Calarm», «open Calarm» abría el Reloj). Ninguna otra app de la App Store se
llama así (búsqueda en EE. UU., México, España y Alemania, 2026-11-11).

El nombre de la ficha se cambia en el **appInfo en PREPARE_FOR_SUBMISSION** de la 1.0.16, junto
con el build que trae el `CFBundleDisplayName` nuevo, para que tienda y pantalla de inicio
cambien a la vez. Las keywords y los subtítulos no cambian.

| Locale | Antes | Después |
|---|---|---|
| es-MX | `Calarm: Alarma y Avisos con IA` (30) | `Calarmi: Alarma, avisos con IA` (30/30) |
| en-US | `Calarm: AI Alarm Clock` (22) | `Calarmi: AI Alarm Clock` (23/30) |
| de-DE | `Calarm: Wecker & Erinnerungen` (29) | `Calarmi: Wecker & Erinnerungen` (30/30) |

En es-MX «Calarmi: Alarma y Avisos con IA» tendría 31 caracteres, uno más del límite: la coma
reemplaza a la «y» sin perder ningún término indexado.

También hay que cambiar «Calarm» por «Calarmi» en la **descripción** y el **texto promocional**
de los tres locales (la descripción se copia de la versión anterior, así que hay que PATCHearla).

**Qué NO cambia:** el bundle ID (`MathyuSolutions.Calarm`), el contenedor de CloudKit, el App
Group, los tipos de registro (`CalarmSharedReminder`, `CalarmSharedCountdown`), el esquema
`calarm://`, el dominio de las invitaciones ni el SKU. Cambiarlos rompería las alarmas
compartidas, los widgets y los enlaces ya enviados.

---

## Calarmi Plus (compras dentro de la app, para 1.0.16)

Freemium: lo esencial sigue gratis y Plus desbloquea extras. Código en
`Calarm/Services/PlusStore.swift` y `Calarm/Views/Plus/`.

| Producto | Product ID | Tipo | Precio (EE. UU.) |
|---|---|---|---|
| Calarmi Plus anual | `MathyuSolutions.Calarm.plus.yearly` | Suscripción auto-renovable, grupo «Calarmi Plus», 1 año | 9,99 USD, con **prueba gratis de 1 semana** (oferta introductoria) |
| Calarmi Plus de por vida | `MathyuSolutions.Calarm.plus.lifetime` | No consumible | 24,99 USD |

**Creados en App Store Connect el 2026-11-11** (por API): grupo
`22567120`, anual `6833343681`, de por vida `6833345416`. Textos en en-US, es-MX, de-DE y pt-BR;
disponibles en los 175 países; prueba gratis de 1 semana en los 175. Precios equivalentes de
Apple a partir de EE. UU., por ejemplo: Brasil R$ 59,90 / R$ 149,90 · México MX$ 199 / MX$ 499 ·
Alemania y España 9,99 € / 29,99 € · Perú S/ 44,90. Captura de revisión subida el mismo día
(paywall en inglés con `-demoPrices`): los dos están en **READY_TO_SUBMIT**.

**Qué desbloquea Plus** (solo para ELEGIRLO; lo ya configurado sigue funcionando sin Plus):
- Retos Arcade: Vuelo, Ovejas, Cañón y Tirachinas.
- Importar tonos propios desde Archivos.
- Más de 3 cuentas regresivas propias (las recibidas no cuentan).
- Íconos de colores: azul, morado, verde y rosa.

**Siempre gratis:** alarmas, repeticiones, calendario, compartir/invitar, personas de confianza,
Siri, el asistente con IA y los retos de Mente, Cuerpo y Levantarte.

**Para poder cobrar** (hecho el 2026-11-11):
1. **Business → Agreements:** *Paid Apps Agreement* **activo desde el 2026-11-11**, con la cuenta
   del BCP (soles; Apple paga en USD), el certificado de estatus extranjero y el W-8BEN (RUC como
   número fiscal; sin tratado, así que Apple retiene 30 % de las ventas en EE. UU.).
2. **App Store Small Business Program** (`developer.apple.com/app-store/small-business-program/enroll/`):
   15 % de comisión en vez de 30 %. Solicitud enviada el 2026-11-11 (sin cuentas asociadas); Apple
   confirma por correo.

**Para la revisión de Apple:**
- Cada producto necesita nombre, descripción, precio y una **captura de la pantalla de compra**:
  `-seedDemoData -demoScreen paywall -demoPrices -AppleLanguages "(en)"` (`-demoPrices` pinta los
  planes con los precios de la tienda del idioma sin StoreKit, así que sirve también con `simctl`).
  Se sube con `POST /v1/subscriptionAppStoreReviewScreenshots` y
  `/v1/inAppPurchaseAppStoreReviewScreenshots`.
- La descripción de la ficha tiene que enlazar los **Términos de uso**. Se usa el EULA estándar de
  Apple: `https://www.apple.com/legal/internet-services/itunes/dev/stdeula/`. Añadir al final de
  la descripción: «Términos de uso: <enlace>» / «Terms of Use: <link>».
- Los productos se envían **junto con la versión 1.0.16**: el primer envío de una compra dentro
  de la app tiene que ir con una versión de la app.
- Nota para el revisor: «Calarmi Plus se ve en Ajustes › Calarmi Plus. Las funciones de Plus
  aparecen con la etiqueta Plus en Editar alarma › Reto para apagar (grupo Arcade), Sonido ›
  Importar audio, y al crear la cuarta cuenta regresiva.»

**Probar en local:** el esquema `Calarm` usa `Calarm.storekit`, así que las compras se simulan al
lanzar desde Xcode (Product › Run). Lanzando con `simctl` la App Store no contesta y la pantalla
muestra «No se pudo conectar». `-demoPlus` simula tener Plus en Debug.

**Descripción de la 1.0.16 en los locales que ya existen:** además de cambiar Calarm → Calarmi,
el párrafo de tonos ya no puede decir que importar audio es gratis. Añadir antes del cierre:
- es-MX: «CALARMI PLUS (OPCIONAL) — Calarmi es gratis. Calarmi Plus suma los retos Arcade, tus
  propios tonos desde Archivos, cuentas regresivas sin límite e íconos de colores. Suscripción
  anual con 1 semana gratis, o un pago único de por vida. La suscripción se renueva sola;
  cancélala cuando quieras en los ajustes de tu cuenta de Apple.» + «Términos de uso: <EULA>».
- en-US: «CALARMI PLUS (OPTIONAL) — Calarmi is free. Calarmi Plus adds Arcade challenges, your
  own tones from Files, unlimited countdowns and colored icons. Yearly subscription with a 1-week
  free trial, or a one-time lifetime purchase. The subscription renews automatically; cancel
  anytime in your Apple Account settings.» + «Terms of Use: <EULA>».

---

## Brasil: ficha pt-BR (para 1.0.16)

La app ya habla portugués (UI, permisos, widgets, Siri y la página de invitación), así que la
ficha pt-BR ya no promete un idioma que la app no tiene. Se añade al crear la 1.0.16: un
**appInfoLocalization** pt-BR (nombre y subtítulo) en el appInfo editable y un
**appStoreVersionLocalization** pt-BR (descripción, keywords, promo, novedades).

**Capturas (hechas el 2026-11-11, sin subir porque la localización pt-BR nace con la 1.0.16):**
6 por set (iPhone 6.9" e iPad 13"), las de la tabla de 1.0.15 menos la 7 (asistente), que la ficha
pt-BR no promete hasta probarlo en portugués. `DemoData` siembra títulos en portugués y
`capture.sh pt` lanza con `-AppleLanguages "(pt-BR)" -AppleLocale pt_BR` (hora en 24 h, «R$ 59,90»):

```sh
DEVICE=<iPhone> WAIT=10 LANGS=pt ./capture_all.sh
DEVICE=<iPad> WAIT=15 LANGS=pt PREFIX=ipad- ./capture_all.sh
python3 slides/make.py iphone pt && python3 slides/make.py ipad pt
./upload_shots.py APP_IPHONE_67 "<locId pt-BR>=slide-pt-*.png"
./upload_shots.py APP_IPAD_PRO_3GEN_129 "<locId pt-BR>=slide-ipad-pt-*.png"
```

Titulares: Toca alto mesmo com o iPhone no *silencioso* · Resolva um jogo para *desligar* ·
Conte os dias até *o que importa* · Aniversários que se repetem *todo ano* · Seu próximo alarme,
direto na *Tela de Início* · Suas reuniões, com um alarme *de verdade*.

- **Nome (27/30):** `Calarmi: Alarme e Lembretes`
- **Subtítulo (30/30):** `Despertador, remédios e agenda`
- **Palavras-chave (96/100):**
```
aniversário,consulta,medicamento,pílula,calendário,reunião,boleto,plantão,família,teams,contagem
```
`boleto` (pagos con vencimiento) y `plantão` (turnos de salud) son los términos locales de
«pago» y «turno».

**Texto promocional (168/170):**
```
Novo: desafios para acordar. Resolva uma conta, um jogo de memória ou uma fase arcade para desligar o alarme e não voltar a dormir. E contagens regressivas com widgets.
```

**Novidades (1.0.16):**
```
• O app agora se chama Calarmi.
• Ícone novo: um despertador com os ponteiros formando um check, com versão para o modo escuro.
• Calarmi em português.
• Calarmi Plus: desafios Arcade, seus próprios toques, contagens regressivas ilimitadas e ícones coloridos. Tudo o que você já usava continua funcionando.
```

**Descrição:**
```
Os alarmes do Relógio servem para te acordar. O Calarmi toca tão alto quanto — mesmo com o iPhone no silencioso, bloqueado ou em Foco — para todo o resto: o remédio das 8h, o aniversário da sua mãe, a consulta no dentista, o boleto que vence dia 3.

MAIS QUE UM DESPERTADOR
• Remédios e consultas: todo dia, às segundas e quartas, ou a cada 21 dias. E vários horários em um só alarme, para os que você toma três vezes ao dia.
• Aniversários e datas especiais: coloque a foto da pessoa e ele se repete todo ano sem você mexer.
• Contas e vencimentos: dia 3 de todo mês, sem falta.
• Plantões e rotinas: segunda às 17h e sábado às 11h, no mesmo alarme.

DESAFIOS PARA ACORDAR DE VERDADE
Para desligar o alarme, resolva uma conta, um jogo de memória ou dê alguns passos. Se você parar o alarme sem resolver, ele volta a tocar.

CONTAGEM REGRESSIVA
Conte os dias que faltam para uma viagem, um show ou um aniversário, com foto e widgets na Tela de Início. Compartilhe com quem vai junto.

SEUS EVENTOS DO CALENDÁRIO, COM ALARME DE VERDADE
O Calarmi lê o Calendário da Apple e coloca até 3 alertas em cada evento: no início, 15 minutos antes, uma hora antes. Se o evento tiver endereço, quando tocar aparece "Ir" no lugar de "Adiar": ele para o alarme e abre o Mapas com a rota. Se for uma reunião do Teams, Zoom ou Google Meet, aparece "Entrar" e você entra sem procurar o link.

CONTROLE SEM DESBLOQUEAR
Pare ou adie o alarme que está tocando pela Atividade ao Vivo e pela Dynamic Island.

PESSOAS DE CONFIANÇA
Deixe alguém da família ou da sua confiança administrar seus alarmes pelo próprio celular: o que essa pessoa programar toca no seu iPhone. O convite vai por link e você remove o acesso quando quiser.

SEUS ALARMES EM TODOS OS SEUS DISPOSITIVOS
Sincronizam pelo seu iCloud. Sem conta nova, sem senha nova.

SEM ANÚNCIOS, SEM RASTREAMENTO, SEM SERVIDORES NOSSOS
Seus alarmes são seus. Sem cadastro, sem análise de terceiros, não vendemos nada.

CALARMI PLUS (OPCIONAL)
O Calarmi é grátis. O Calarmi Plus adiciona os desafios Arcade, seus próprios toques do app Arquivos, contagens regressivas ilimitadas e ícones coloridos. Assinatura anual com 1 semana grátis, ou pagamento único vitalício. A assinatura renova automaticamente; cancele quando quiser nos ajustes da sua Conta Apple.

Termos de uso: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/

Para quem não quer perder o que importa.
```

La descripción no menciona el asistente ni Siri a propósito: las frases de Siri en portugués y el
asistente con mensajes en portugués están implementados pero **sin probar en un dispositivo**.
Cuando se prueben, añadir el párrafo «FALE E PRONTO» con un ejemplo real que haya funcionado.

---

## Ficha propuesta para 1.0.8 (2026-09-09)

Apple indexa **nombre + subtítulo + keywords como una sola bolsa**: repetir una palabra en
dos campos no la posiciona mejor, solo gasta caracteres. La **descripción no se indexa** —
su único trabajo es convertir a quien ya llegó. El nombre pesa más que el subtítulo, y el
subtítulo más que las keywords, así que los términos con más volumen van en el nombre.

Lo que había hasta 1.0.7 gastaba la mitad del presupuesto: es-MX repetía `alarma`,
`cumpleaños` y `evento` (ya estaban en nombre y subtítulo), más 8 caracteres en los espacios
después de cada coma, más `equipos` — que nadie busca: quien busca alarmas para sus reuniones
escribe `teams`. en-US repetía 5 de 10 términos y dejaba 20 caracteres sin usar.

| | es-MX | en-US |
|---|---|---|
| Términos indexados antes | 12 | 11 |
| Términos indexados después | 17 | 20 |

### es-MX

- **Nombre (30/30)**: `Calarm: Alarma y Avisos con IA`
- **Subtítulo (27/30)**: `Despertador y recordatorios`
- **Keywords (96/100)**:
```
medicamento,pastilla,cita,cumpleaños,aniversario,evento,calendario,reunión,compartida,pago,turno
```

### en-US

- **Name (22/30)**: `Calarm: AI Alarm Clock`
- **Subtitle (27/30)**: `Birthdays, meds & reminders`
- **Keywords (95/100)**:
```
anniversary,medication,pill,appointment,shared,family,bill,shift,recurring,calendar,teams,event
```

### de-DE (nuevo en 1.0.9)

Alemania y toda la UE estuvieron **bloqueadas desde el lanzamiento** por el estado de
comerciante del Digital Services Act (ver la sección "Bloqueo en la UE"). La ficha alemana se
prepara igual por dos razones: **Suiza y Liechtenstein sí están disponibles** y sus usuarios
tienen el iPhone en alemán, así que la ven desde el primer día; y el día que se resuelva el
DSA, Alemania y Austria abren con la ficha ya puesta.

- **Name (29/30)**: `Calarm: Wecker & Erinnerungen`
- **Subtitle (30/30)**: `Geburtstage und Termine mit KI`
- **Keywords (98/100)**:
```
medikament,tablette,jahrestag,kalender,besprechung,geteilt,familie,rechnung,schicht,hochzeit,teams
```

17 términos indexados. `Wecker` y `Erinnerungen` son los dos de más volumen de la categoría en
alemán y van en el nombre; `KI` (no "AI") es como se busca la inteligencia artificial en alemán.

**La app sigue en inglés para ellos.** La descripción alemana por eso no cita botones en alemán
—en pantalla dicen "Go", "Join", "Snooze"— ni promete Siri en alemán: las frases de Siri solo
existen en español e inglés, y el asistente entiende esos dos idiomas. La descripción lo dice
al final, para no ganarse reseñas de una estrella por sorpresa.

### Locales por agregar — después de las capturas, no antes

`es-ES` y `en-GB` no necesitan tocar la app (la UI ya está en español e inglés) y cada uno es
una bolsa de keywords más. Pero **una localización sin capturas propias hereda las del idioma
primario**, que hoy están en inglés: agregar es-ES antes de subir capturas en español
reproduce en España exactamente el problema que tiene es-MX. Orden: capturas primero.

- **es-ES** — subtítulo `Avisos, citas y cumpleaños` (26/30), keywords (92/100):
  `medicación,pastilla,aniversario,evento,calendario,reunión,compartida,recibo,turno,boda,teams`
- **en-GB** — keywords (92/100):
  `anniversary,medication,tablet,shared,family,bill,shift,rota,recurring,calendar,teams,meeting`

Portugués (Brasil) es el mercado grande que falta, pero va junto con la UI traducida: una
ficha en un idioma que la app no habla se paga en reseñas de una estrella.

## Categoría
- **Primaria**: Productivity
- **Secundaria**: Lifestyle

## Precio
- **Gratis** (cambiable después si decides agregar IAP "Calarm Pro")

## Edad mínima
- 4+

---

## Descripción 1.0.8 (4000 char máx)

No se indexa: está escrita para convertir. Cuenta lo que la ficha de 1.0.7 no contaba —el
asistente con Apple Intelligence, los tonos y el audio importado, personas de confianza, la
Isla Dinámica, los varios horarios por alarma y la sincronización por iCloud— y ya no menciona
AlarmKit, SwiftData ni CloudKit, que a nadie que busca una alarma le dicen nada.

### es-MX

```
Las alarmas del Reloj sirven para despertarte. Calarm suena igual de fuerte —aunque el iPhone esté en silencio, bloqueado o en modo Enfoque— para todo lo demás: la pastilla de las 8, el cumpleaños de tu mamá, la cita del dentista, el pago que vence el 3.

MÁS QUE UN DESPERTADOR
• Medicamentos y citas: cada día, los lunes y miércoles, o cada 21 días. Y varios horarios en una sola alarma, para las que se toman tres veces al día.
• Cumpleaños y aniversarios: ponle la foto de la persona y se repite cada año sin que la toques.
• Pagos y vencimientos: el 3 de cada mes, sin falta.
• Turnos y rutinas: lunes a las 5 p. m. y sábado a las 11 a. m., en la misma alarma.

DÍSELO Y LISTO
"Recuérdame la pastilla todos los días a las 9." El asistente de Calarm la programa por ti con Apple Intelligence, sin que nada salga de tu iPhone. Con Siri también: "Pon una alarma en Calarm." (El asistente necesita un iPhone compatible con Apple Intelligence.)

TUS EVENTOS DEL CALENDARIO, CON ALARMA DE VERDAD
Calarm lee tu Calendario de Apple y le pone hasta 3 avisos a cada evento: al inicio, 15 minutos antes, una hora antes. Si el evento tiene dirección, cuando suena aparece "Ir" en lugar de "Posponer": detiene la alarma y abre Mapas con la ruta. Si es una reunión de Teams, Zoom o Google Meet, aparece "Unirse" y entras sin buscar el enlace.

ELIGE CÓMO SUENA
Seis tonos —Campana, Marimba, Radar, Arpegio, Pulso y Arpa— o tu propio audio importado desde Archivos. Cada alarma puede tener el suyo.

CONTRÓLALA SIN DESBLOQUEAR
Detén o pospón la alarma que está sonando desde la Live Activity y la Isla Dinámica.

PERSONAS DE CONFIANZA
Deja que tu pareja, un familiar o tu asistente administre tus alarmas desde su teléfono: lo que programen suena en tu iPhone. La invitación llega por Mensajes y le quitas el acceso cuando quieras.

TUS ALARMAS EN TODOS TUS DISPOSITIVOS
Se sincronizan por tu iCloud. Sin cuenta nueva, sin contraseña nueva.

SIN ANUNCIOS, SIN SEGUIMIENTO, SIN SERVIDORES NUESTROS
Tus alarmas son tuyas. No hay registro, no hay analítica de terceros, no vendemos nada.

Para quienes no quieren perderse lo importante.
```

### en-US

```
The Clock app's alarms are for waking up. Calarm rings just as loud — even when your iPhone is silent, locked or in Focus — for everything else: the 8 a.m. pill, your mom's birthday, the dentist at 4, the bill due on the 3rd.

MORE THAN A WAKE-UP ALARM
• Meds and appointments: every day, Mondays and Wednesdays, or every 21 days. And several times in a single alarm, for the ones you take three times a day.
• Birthdays and anniversaries: add the person's photo and it repeats every year on its own.
• Bills and due dates: the 3rd of every month, no exceptions.
• Shifts and routines: Monday at 5 p.m. and Saturday at 11 a.m., in the same alarm.

JUST SAY IT
"Remind me to take my pill every day at 9." Calarm's assistant schedules it with Apple Intelligence, and nothing leaves your iPhone. Siri works too — to Siri it's "Cal Alarm": "Hey Siri, set an alarm in Cal Alarm." (The assistant needs an iPhone that supports Apple Intelligence.)

YOUR CALENDAR EVENTS, WITH A REAL ALARM
Calarm reads your Apple Calendar and gives each event up to 3 alerts: at start, 15 minutes before, an hour before. If the event has an address, "Go" replaces "Snooze" when it rings: it stops the alarm and opens Maps with directions. If it's a Teams, Zoom or Google Meet call, "Join" takes you straight in.

CHOOSE HOW IT SOUNDS
Six tones — Chime, Marimba, Radar, Arpeggio, Pulse and Harp — or your own audio imported from Files. Every alarm can have its own.

CONTROL IT WITHOUT UNLOCKING
Stop or snooze the ringing alarm from the Live Activity and the Dynamic Island.

TRUSTED HELPERS
Let your partner, a family member or your assistant manage your alarms from their phone: what they schedule rings on your iPhone. The invite arrives over Messages, and you can revoke access whenever you want.

YOUR ALARMS ON ALL YOUR DEVICES
They sync through your own iCloud. No new account, no new password.

NO ADS, NO TRACKING, NO SERVERS OF OURS
Your alarms are yours. No sign-up, no third-party analytics, nothing to sell.

For people who refuse to miss what matters.
```

---

## Capturas (1.0.15) — subidas al borrador el 2026-11-10

El 82 % de las primeras descargas llega desde la búsqueda (279 de 339 en 90 días), y el
resultado de búsqueda solo enseña las **tres primeras** capturas. Las de 1.0.8 abrían con la
lista, un cumpleaños y el selector de recurrencia: nada de lo que distingue a Calarm de otro
despertador. Orden nuevo, 7 por set (iPhone 6.9" y iPad 13", en es-MX, en-US y de-DE):

| # | Pantalla (`-demoScreen`) | en-US |
|---|---|---|
| 1 | `list` (ahora con «Despertador» arriba, con reto) | Rings loud even when your iPhone is *silent* |
| 2 | `challenge` (cálculo) | Solve a game to *turn it off* |
| 3 | `countdowns` | Count down the days to *what matters* |
| 4 | `editor` (cumpleaños) | Birthdays that repeat *on their own*, every year |
| 5 | `widgets` | Your next alarm, right on your *Home Screen* |
| 6 | `agenda` («Join in Teams») | Your meetings, with a *real alarm* |
| 7 | `assistant` | Just say it — with *Apple Intelligence* |

Salieron la recurrencia y los tonos. Para el reto se probaron también Vuelo, Parejas, Ovejas,
Cañón y el selector: los Arcade dejan media pantalla vacía en el primer fotograma y el selector
es un formulario largo; el cálculo llena la pantalla y se entiende sin leer. La cuenta regresiva
de demo se llamaba «Concierto de Coldplay»: ahora «Concierto en el estadio», sin artistas reales.
Titulares de es y de en `Tools/appstore/slides/make.py`. Todo se regenera con
`Tools/appstore/capture_all.sh` + `make.py` (ver su README).

## Capturas (1.0.8) — reales, generadas del simulador

Las de mayo eran renders generados (`ChatGPT Image May 23, 2026…`), en inglés, con la lista
anterior al rediseño de 1.0.5, y **es-MX no tenía ninguna**: heredaba las de en-US. Ahora los
dos locales tienen su propio set, capturado de la app corriendo, en su idioma.

| Set | Tamaño | Cuántas |
|---|---|---|
| `APP_IPHONE_67` (6.9") | 1320×2868 | 6 por locale |
| `APP_IPAD_PRO_3GEN_129` (13") | 2064×2752 | 6 por locale |

El set de 6.5" se eliminó: con uno de 6.9" Apple escala para los tamaños menores, y mantener
uno viejo en inglés era peor que no tenerlo.

Las seis pantallas: lista con grupos y categorías · editor de un cumpleaños (anual, dos
avisos) · selector de recurrencia con próximas ocurrencias · calendario con tres eventos y el
botón "Unirse en Teams" · asistente con Apple Intelligence · selector de tonos.

### Cómo regenerarlas

`DemoData.swift` (solo DEBUG) siembra siete alarmas, una categoría propia y tres eventos de
calendario; los títulos siguen el idioma de lanzamiento, porque el título de una alarma es
contenido del usuario. `-demoScreen` abre una pantalla directamente, así que la corrida no
depende de tocar nada:

```
xcodebuild -scheme Calarm -destination "platform=iOS Simulator,id=<UDID>" build   # sin CODE_SIGNING_ALLOWED=NO
xcrun simctl install <UDID> <ruta>/Calarm.app
xcrun simctl privacy <UDID> grant calendar MathyuSolutions.Calarm
xcrun simctl status_bar <UDID> override --time "9:41" --batteryState charged --batteryLevel 100
xcrun simctl launch <UDID> MathyuSolutions.Calarm -seedDemoData -AppleLanguages "(es)" -demoScreen list
xcrun simctl io <UDID> screenshot lista.png
```

Pantallas disponibles: `list`, `editor`, `recurrence`, `tones`, `assistant`, `settings`,
`helpers`, `calendar` (la vista de mes, desde 1.0.13) y `agenda` (la lista de eventos de
siempre, la de la captura «Unirse en Teams»). El permiso de alarmas aparece una vez por
instalación: se acepta con Enter (`key code 36`) sobre la ventana del simulador. Sin ventana
(Xcode 27 ya no trae Simulator.app) se evita el diálogo con
`xcrun simctl spawn <UDID> defaults write MathyuSolutions.Calarm settings.alarmsEnabled -bool NO`
antes de lanzar, a costa de que los eventos salgan con la campana tachada. Reinstalar encima
conserva datos y permisos.

Los titulares se componen sobre la captura con `Tools/appstore/slides/make.py` (Chrome headless
al tamaño exacto) y se suben con `Tools/appstore/upload_shots.py`, que crea el set, reserva cada
asset, manda los bytes con las `uploadOperations` y confirma con el checksum MD5. Todo el
pipeline —capturas, composición, subida, espera del build y envío a revisión— está en
`Tools/appstore/`, con su README.

---

## What's New (1.0.8)

Español:
```
• Bienvenida nueva: cinco pantallas que te cuentan para qué sirve Calarm la primera vez que la abres, en lugar de una sola lista de features
• Comparte Calarm desde Ajustes, con un toque
• Las invitaciones a personas de confianza ahora llevan el enlace para descargar Calarm: quien la reciba puede instalarla y aceptar sin buscar nada
```

Inglés:
```
• A new welcome: five screens that tell you what Calarm is for the first time you open it, instead of a single list of features
• Share Calarm from Settings with a single tap
• Invitations to trusted helpers now include the link to download Calarm, so whoever gets one can install it and accept without hunting for anything
```

---

## Descripción de-DE (1.0.9)

```
Die Wecker der Uhr-App sind fürs Aufstehen da. Calarm klingelt genauso laut – auch wenn das iPhone stumm, gesperrt oder im Fokus ist – für alles andere: die Tablette um 8, Mamas Geburtstag, der Zahnarzttermin um 16 Uhr, die Rechnung am 3.

MEHR ALS EIN WECKER
• Medikamente und Termine: jeden Tag, montags und mittwochs, oder alle 21 Tage. Und mehrere Uhrzeiten in einem einzigen Alarm, für alles, was dreimal täglich ansteht.
• Geburtstage und Jahrestage: Foto der Person hinzufügen, und der Alarm wiederholt sich jedes Jahr von selbst.
• Rechnungen und Fristen: am 3. jedes Monats, ohne Ausnahme.
• Schichten und Routinen: montags um 17 Uhr und samstags um 11 Uhr, im selben Alarm.

DEINE KALENDERTERMINE, MIT EINEM ECHTEN ALARM
Calarm liest deinen Apple Kalender und gibt jedem Termin bis zu 3 Hinweise: zum Start, 15 Minuten vorher, eine Stunde vorher. Hat der Termin eine Adresse, stoppt ein Tippen den Alarm und öffnet Karten mit der Route. Ist es ein Teams-, Zoom- oder Meet-Meeting, kommst du mit einem Tippen direkt hinein, ohne den Link zu suchen.

SAG ES EINFACH
„Remind me to take my pill every day at 9." Der Assistent legt den Alarm für dich an – mit Apple Intelligence, und nichts verlässt dein iPhone. (Der Assistent benötigt ein iPhone, das Apple Intelligence unterstützt.)

WÄHLE, WIE ER KLINGT
Sechs Töne – Glocke, Marimba, Radar, Arpeggio, Puls und Harfe – oder dein eigenes Audio aus der Dateien-App. Jeder Alarm kann seinen eigenen haben.

STEUERE IHN, OHNE ZU ENTSPERREN
Stoppe oder schlummere den klingelnden Alarm direkt in der Live-Aktivität und der Dynamic Island.

VERTRAUENSPERSONEN
Lass deinen Partner, ein Familienmitglied oder deine Assistenz deine Alarme vom eigenen Telefon aus verwalten: Was sie einstellen, klingelt auf deinem iPhone. Die Einladung kommt per Nachrichten, und du kannst den Zugriff jederzeit wieder entziehen.

DEINE ALARME AUF ALLEN GERÄTEN
Sie synchronisieren sich über deine eigene iCloud. Kein neues Konto, kein neues Passwort.

KEINE WERBUNG, KEIN TRACKING, KEINE SERVER VON UNS
Deine Alarme gehören dir. Keine Anmeldung, keine Analyse durch Dritte, nichts zu verkaufen.

Für alle, die nichts Wichtiges verpassen wollen.

Hinweis: Die App-Oberfläche ist auf Englisch und Spanisch verfügbar.
```

### Texto promocional de-DE

```
Nicht nur zum Aufwachen: Tabletten, Geburtstage, Termine, Rechnungen und Schichten. Klingelt laut, auch wenn das iPhone stumm oder gesperrt ist.
```

---

## What's New (1.0.9)

Español:
```
• Corregido: en un iPhone configurado en un idioma que Calarm no habla —alemán, portugués, japonés— la app se veía a medias en español, con las fechas en inglés. Ahora se ve entera en inglés
```

Inglés:
```
• Fixed: on an iPhone set to a language Calarm doesn't speak — German, Portuguese, Japanese — the app showed up half in Spanish, with dates in English. Now it shows up fully in English
```

Alemán:
```
• Behoben: Auf einem iPhone, dessen Sprache Calarm nicht spricht, erschien die App halb auf Spanisch, mit englischen Datumsangaben. Jetzt erscheint sie vollständig auf Englisch
```

## Versión 1.1.4 (2026-12-26): cuentas regresivas con hora y alarmas para todos

Primero a TestFlight. La alarma de una cuenta regresiva viaja con la invitación, así que a
quien se invita le suena solo si también tiene esta versión (o la 1.1.7 de Android); con una
anterior sigue viendo la cuenta regresiva, sin su alarma. No cambia App Privacy: no se recoge
ningún dato nuevo. En alemán la app se ve en inglés.

### What's New (1.1.4)

Español:
```
• Ponle hora a una cuenta regresiva: ahora se ve en ella y su alarma se crea sola.
• Si invitas a alguien, la alarma también le suena. Cada uno puede apagar la suya.
• ¿Agregas más alarmas al evento? Elige si cada una es para todos o solo para ti.
```

Inglés:
```
• Add a time to a countdown: it now shows on it, and its alarm is created for you.
• Invite someone and the alarm rings for them too. Each person can turn theirs off.
• Adding more alarms to the event? Choose whether each one is for everyone or only for you.
```

Alemán:
```
• Gib einem Countdown eine Uhrzeit: Sie wird jetzt angezeigt und der Wecker dafür automatisch erstellt.
• Lädst du jemanden ein, klingelt der Wecker auch dort. Jeder kann seinen eigenen ausschalten.
• Weitere Wecker für das Ereignis? Wähle, ob sie für alle oder nur für dich sind.
```

Portugués:
```
• Coloque um horário na contagem regressiva: agora ele aparece nela e o alarme é criado sozinho.
• Se você convidar alguém, o alarme também toca para essa pessoa. Cada um pode desligar o seu.
• Vai adicionar mais alarmes ao evento? Escolha se cada um é para todos ou só para você.
```

## Versión 1.1.3 (2026-12-21): Siri, avisos y Ajustes más cortos

Primero a TestFlight. La 1.1.2 ya salió en el App Store (2026-12-16), así que Xcode Cloud no
podía subir otra build con ese número. Los avisos son notificaciones locales: no cambia App
Privacy, no se recoge ningún dato nuevo. En alemán la app se ve en inglés: por eso el menú va
en inglés en esas notas.

### What's New (1.1.3)

Español:
```
• Siri ahora entiende «Calarmi». Pídele que active, desactive o abra una alarma por su nombre.
• Si llevas un día sin abrir Calarmi, te avisa la víspera de un evento con alarma, un cumpleaños o una cuenta regresiva. Como mucho un aviso al día; se apagan en Ajustes › Notificaciones.
• Ajustes más cortos y fáciles de leer.
```

Inglés:
```
• Siri now understands "Calarmi". Ask it to turn an alarm on or off, or open it, by name.
• If you haven't opened Calarmi in a day, it lets you know the evening before an event with an alarm, a birthday or a countdown. At most one a day; turn them off in Settings › Notifications.
• Shorter, easier-to-read Settings.
```

Alemán:
```
• Siri versteht jetzt „Calarmi". Bitte Siri, einen Wecker per Name ein- oder auszuschalten oder zu öffnen.
• Wenn du Calarmi einen Tag lang nicht geöffnet hast, erinnert es dich am Vorabend an einen Termin mit Wecker, einen Geburtstag oder einen Countdown. Höchstens einmal am Tag; ausschalten unter Settings › Notifications.
• Kürzere, leichter lesbare Einstellungen.
```

Portugués:
```
• A Siri agora entende "Calarmi". Peça para ela ativar, desativar ou abrir um alarme pelo nome.
• Se você passar um dia sem abrir o Calarmi, ele avisa na véspera de um evento com alarme, um aniversário ou uma contagem regressiva. No máximo um aviso por dia; desative em Ajustes › Notificações.
• Ajustes mais curtos e fáceis de ler.
```

## Versión 1.1.2 (2026-12-14): flexiones y sentadillas

Primero a TestFlight. Las flexiones usan la cámara frontal con el modelo de postura de Vision,
todo en el teléfono: el permiso de cámara (`NSCameraUsageDescription`) ahora nombra también
las flexiones. No cambia App Privacy: no se recoge ningún dato nuevo.

### What's New (1.1.2)

Español:
```
• Nuevos retos para levantarte: «Flexiones» y «Sentadillas».
• En las flexiones, apoya el teléfono de pie en el suelo, mirando hacia ti: la cámara cuenta cada flexión. No se graba nada y nada sale del teléfono. Si prefieres no usar la cámara, se cuentan con la pantalla.
• En las sentadillas, el teléfono va en la mano y el sensor de movimiento cuenta cada una.
• Al agregar otro horario a una alarma, ahora empieza el mismo día, una hora después del primero, y se repite como él.
```

Inglés:
```
• New get-up challenges: "Push-ups" and "Squats".
• For push-ups, stand the phone up on the floor, facing you: the camera counts each push-up. Nothing is recorded and nothing leaves your phone. If you'd rather not use the camera, they're counted with the screen.
• For squats, hold the phone in your hand and the motion sensor counts each one.
• A newly added schedule now starts the same day, an hour after the first one, and repeats like it.
```

Alemán:
```
• Neue Aufsteh-Aufgaben: „Liegestütze" und „Kniebeugen".
• Bei Liegestützen stellst du das Telefon aufrecht auf den Boden, zu dir gerichtet: Die Kamera zählt jeden Liegestütz. Nichts wird aufgenommen und nichts verlässt dein Telefon. Wenn du die Kamera lieber nicht nutzt, wird mit dem Bildschirm gezählt.
• Bei Kniebeugen hältst du das Telefon in der Hand und der Bewegungssensor zählt jede einzelne.
• Eine neu hinzugefügte Zeit beginnt jetzt am selben Tag, eine Stunde nach der ersten, und wiederholt sich wie sie.
```

Portugués:
```
• Novos desafios para levantar: "Flexões" e "Agachamentos".
• Nas flexões, apoie o celular em pé no chão, virado para você: a câmera conta cada flexão. Nada é gravado e nada sai do celular. Se preferir não usar a câmera, elas são contadas com a tela.
• Nos agachamentos, o celular fica na mão e o sensor de movimento conta cada um.
• Um horário recém-adicionado agora começa no mesmo dia, uma hora depois do primeiro, e se repete como ele.
```

## Versión 1.1.1 (2026-11-30): las alarmas de una cuenta regresiva

Primero a TestFlight. La unión alarma ↔ cuenta es de cada dispositivo (`CountdownLinkStore`,
en UserDefaults): no toca el esquema de CloudKit ni lo compartido.

### What's New (1.1.1)

Español:
```
• Las alarmas que pones desde una cuenta regresiva ahora salen en su pantalla, y cada alarma muestra a qué cuenta pertenece. También al revés: la cuenta que creas desde una alarma queda unida a ella.
• En una cuenta regresiva compartida, un aviso recuerda que las alarmas no se comparten con ella: cada una se invita aparte.
• Corregido: al posponer una alarma con varios avisos, a veces no volvía a sonar. Ahora lo pospuesto siempre vuelve a sonar
```

Inglés:
```
• Alarms you set from a countdown now show up on its screen, and each alarm shows which countdown it belongs to. It works the other way too: a countdown you create from an alarm stays linked to it.
• On a shared countdown, a note reminds you that alarms aren't shared with it: invite people to each alarm separately.
• Fixed: snoozing an alarm with several alerts sometimes meant it didn't ring again. A snoozed alarm now always rings again
```

Alemán:
```
• Wecker, die du aus einem Countdown stellst, erscheinen jetzt auf seinem Bildschirm, und jeder Wecker zeigt, zu welchem Countdown er gehört. Auch umgekehrt: Ein Countdown, den du aus einem Wecker erstellst, bleibt mit ihm verbunden.
• Bei einem geteilten Countdown erinnert ein Hinweis daran, dass Wecker nicht mitgeteilt werden: Lade zu jedem Wecker einzeln ein.
• Behoben: Beim Schlummern eines Weckers mit mehreren Erinnerungen klingelte er manchmal nicht wieder. Jetzt klingelt ein geschlummerter Wecker immer erneut
```

Portugués:
```
• Os alarmes que você define a partir de uma contagem regressiva agora aparecem na tela dela, e cada alarme mostra a qual contagem pertence. Também ao contrário: a contagem que você cria a partir de um alarme fica ligada a ele.
• Numa contagem regressiva compartilhada, um aviso lembra que os alarmes não são compartilhados com ela: convide para cada alarme separadamente.
• Corrigido: ao adiar um alarme com vários avisos, às vezes ele não tocava de novo. Agora um alarme adiado sempre toca de novo
```

## Versión 1.1 (2026-11-24): cuenta obligatoria

La 1.0.19 no llegó a enviarse: sus notas van dentro de la 1.1. Build de Xcode Cloud > 83.

### What's New (1.1)

Español:
```
• Ahora inicias sesión con Apple, Google o tu correo. Tu nombre sale de tu cuenta y lo cambias en Ajustes › Cuenta, donde también puedes cerrar sesión o borrar tu cuenta.
• Compartir alarmas y cuentas regresivas, y las personas de confianza, ahora van con tu cuenta.
• Nuevo: desde una alarma de cumpleaños, aniversario o pago, crea con un toque una cuenta regresiva de los días que faltan.
• Tus alarmas siguen en tu iPhone y suenan aunque no haya conexión.
```

Inglés:
```
• You now sign in with Apple, Google or your email. Your name comes from your account and you can change it in Settings › Account, where you can also sign out or delete your account.
• Sharing alarms and countdowns, and trusted helpers, now work through your account.
• New: from a birthday, anniversary or payment alarm, create a countdown of the days left with one tap.
• Your alarms stay on your iPhone and ring even without a connection.
```

Alemán:
```
• Du meldest dich jetzt mit Apple, Google oder deiner E-Mail an. Dein Name kommt aus deinem Konto; ändern kannst du ihn unter Einstellungen › Konto, wo du dich auch abmelden oder dein Konto löschen kannst.
• Wecker und Countdowns teilen sowie Vertrauenspersonen laufen jetzt über dein Konto.
• Neu: Erstelle mit einem Tipp aus einem Geburtstags-, Jahrestags- oder Zahlungswecker einen Countdown der verbleibenden Tage.
• Deine Wecker bleiben auf deinem iPhone und klingeln auch ohne Verbindung.
```

Portugués:
```
• Agora você entra com a Apple, o Google ou seu e-mail. Seu nome vem da sua conta e você o muda em Ajustes › Conta, onde também pode sair ou apagar sua conta.
• Compartilhar alarmes e contagens regressivas, e as pessoas de confiança, agora funcionam com a sua conta.
• Novo: a partir de um alarme de aniversário, data especial ou pagamento, crie com um toque uma contagem regressiva dos dias que faltam.
• Seus alarmes continuam no seu iPhone e tocam mesmo sem conexão.
```

### Descripción: lo que cambia respecto de la 1.0.18

La línea de iCloud y el bloque «sin servidores nuestros» ya no son ciertos con la cuenta:

| Locale | Antes | Ahora |
|---|---|---|
| es-MX | Se sincronizan por tu iCloud. Sin cuenta nueva, sin contraseña nueva. | Se sincronizan solas por tu iCloud privado, sin configurar nada. |
| es-MX | SIN ANUNCIOS, SIN SEGUIMIENTO, SIN SERVIDORES NUESTROS | SIN ANUNCIOS NI SEGUIMIENTO |
| es-MX | Tus alarmas son tuyas. No hay registro, no hay analítica de terceros, no vendemos nada. | Tus alarmas son tuyas y se quedan en tu iPhone. Inicias sesión con Apple, Google o tu correo; fuera del iPhone solo guardamos tu cuenta y lo que decides compartir. Sin analítica de terceros, y puedes borrar tu cuenta desde la app. |
| en-US | They sync through your own iCloud. No new account, no new password. | They sync on their own through your private iCloud, with nothing to set up. |
| en-US | NO ADS, NO TRACKING, NO SERVERS OF OURS | NO ADS, NO TRACKING |
| en-US | Your alarms are yours. No sign-up, no third-party analytics, nothing to sell. | Your alarms are yours and stay on your iPhone. Sign in with Apple, Google or your email; off your iPhone we only keep your account and what you choose to share. No third-party analytics, and you can delete your account from the app. |
| pt-BR | Sincronizam pelo seu iCloud. Sem conta nova, sem senha nova. | Sincronizam sozinhos pelo seu iCloud privado, sem configurar nada. |
| pt-BR | SEM ANÚNCIOS, SEM RASTREAMENTO, SEM SERVIDORES NOSSOS | SEM ANÚNCIOS NEM RASTREAMENTO |
| pt-BR | Seus alarmes são seus. Sem cadastro, sem análise de terceiros, não vendemos nada. | Seus alarmes são seus e ficam no seu iPhone. Entre com a Apple, o Google ou seu e-mail; fora do iPhone só guardamos sua conta e o que você decide compartilhar. Sem análise de terceiros, e você pode apagar sua conta pelo app. |
| de-DE | Sie synchronisieren sich über deine eigene iCloud. Kein neues Konto, kein neues Passwort. | Sie synchronisieren sich von selbst über deine private iCloud, ohne Einrichtung. |
| de-DE | KEINE WERBUNG, KEIN TRACKING, KEINE SERVER VON UNS | KEINE WERBUNG, KEIN TRACKING |
| de-DE | Deine Alarme gehören dir. Keine Anmeldung, keine Analyse durch Dritte, nichts zu verkaufen. | Deine Alarme gehören dir und bleiben auf deinem iPhone. Melde dich mit Apple, Google oder deiner E-Mail an; außerhalb des iPhones speichern wir nur dein Konto und was du teilst. Keine Analyse durch Dritte, und du kannst dein Konto in der App löschen. |

### Notas para App Review (1.1)

Ver el texto enviado en App Store Connect › App Review Information. Argumento de la regla 5.1.1(v):
las funciones centrales dependen de la cuenta (compartir entre personas en iPhone y Android con
avisos push, personas de confianza que administran alarmas ajenas); hay Sign in with Apple; borrar
la cuenta está en Ajustes › Cuenta; las alarmas viven en el teléfono y suenan sin sesión. Cuenta de
prueba: `calarmi-firebase/.secrets/review-account.txt` (la contraseña la escribe Mathyu en ASC).

## What's New (1.0.19)

Español:
```
• Nuevo: desde una alarma de cumpleaños, aniversario o pago, crea con un toque una cuenta regresiva de los días que faltan. Llega ya lista con su nombre, foto o ícono y color
```

Inglés:
```
• New: from a birthday, anniversary or payment alarm, create a countdown of the days left with one tap. It comes ready with its name, photo or icon and color
```

Alemán:
```
• Neu: Erstelle mit einem Tipp aus einem Geburtstags-, Jahrestags- oder Zahlungswecker einen Countdown der verbleibenden Tage. Er kommt fertig mit Name, Foto oder Symbol und Farbe
```

Portugués:
```
• Novo: a partir de um alarme de aniversário, data especial ou pagamento, crie com um toque uma contagem regressiva dos dias que faltam. Ela já vem pronta com nome, foto ou ícone e cor.
```

## What's New (1.0.18)

Español:
```
• Nuevo: tu nombre. Lo pones una vez, o lo tomas de tu cuenta de Apple, y quienes comparten alarmas y cuentas regresivas contigo ven quién eres en lugar de «Alguien»
• Corregido: una alarma podía quedarse sin programar y no sonar, por ejemplo una que te compartieron. Ahora Calarmi revisa cada alarma con el sistema y la vuelve a programar si hace falta, y ya no suena repetida
• Corregido: al posponer una alarma con varios avisos, los pospuestos se acumulaban y sonaban varios a la vez. Ahora queda uno solo, y «Detener» los calla todos
• Las invitaciones llegan con un enlace más corto y un mensaje que dice de un vistazo de qué se trata
```

Inglés:
```
• New: your name. Set it once, or take it from your Apple Account, and people who share alarms and countdowns with you see who you are instead of "Someone"
• Fixed: an alarm could end up unscheduled and not ring, for example one shared with you. Calarmi now checks every alarm with the system and schedules it again when needed, and it no longer rings twice
• Fixed: snoozing an alarm with several alerts stacked the snoozes so several rang at once. Now there's just one, and Stop silences them all
• Invitations come with a shorter link and a message that says at a glance what it's about
```

Alemán:
```
• Neu: dein Name. Gib ihn einmal ein oder übernimm ihn aus deinem Apple Account, und wer Wecker und Countdowns mit dir teilt, sieht, wer du bist, statt „Someone"
• Behoben: Ein Wecker konnte ungeplant bleiben und nicht klingeln, zum Beispiel ein mit dir geteilter. Calarmi prüft jetzt jeden Wecker beim System und plant ihn bei Bedarf neu, und er klingelt nicht mehr doppelt
• Behoben: Beim Schlummern eines Weckers mit mehreren Erinnerungen stapelten sich die Schlummerzeiten und mehrere klingelten gleichzeitig. Jetzt bleibt nur eine, und „Stopp" beendet alle
• Einladungen kommen mit einem kürzeren Link und einer Nachricht, die auf einen Blick sagt, worum es geht
```

Portugués:
```
• Novo: seu nome. Defina uma vez, ou use o da sua conta Apple, e quem compartilha alarmes e contagens regressivas com você vê quem você é em vez de "Alguém".
• Corrigido: um alarme podia ficar sem agendamento e não tocar, por exemplo um compartilhado com você. Agora o Calarmi confere cada alarme com o sistema e agenda de novo quando precisa, e ele não toca mais repetido.
• Corrigido: ao adiar um alarme com vários avisos, os adiamentos se acumulavam e vários tocavam juntos. Agora fica só um, e "Parar" silencia todos.
• Os convites chegam com um link mais curto e uma mensagem que diz de cara do que se trata.
```

## What's New (1.0.17)

La 1.0.16 nunca salió: se retiró de la revisión y se reenvió como 1.0.17 con el dominio propio, así que
estas novedades suman las de la 1.0.16.

Español:
```
• Calarm ahora se llama Calarmi: más fácil de recordar y de decir. Tus alarmas, cuentas regresivas y alarmas compartidas siguen igual
• Ícono nuevo: un despertador cuyas agujas forman un check, con versión para el modo oscuro
• Nuevo: Calarmi Plus, opcional. Suma los retos Arcade, tus propios tonos desde Archivos, cuentas regresivas sin límite e íconos de colores, con una suscripción anual con 1 semana gratis o un pago único. Lo que ya tenías configurado sigue funcionando sin pagar
• Nuevo: Calarmi en portugués de Brasil
• Corregido: los avisos de permisos (calendario, contactos, micrófono…) salían en español aunque usaras la app en inglés
• Las invitaciones a alarmas y cuentas regresivas llegan con un enlace de calarmi.mathyusolutions.com, la nueva web de Calarmi
```

Inglés:
```
• Calarm is now Calarmi: easier to remember and to say. Your alarms, countdowns and shared alarms stay the same
• New icon: an alarm clock whose hands make a check mark, with a Dark Mode version
• New: Calarmi Plus, optional. It adds Arcade challenges, your own tones from Files, unlimited countdowns and colored app icons, with a yearly subscription with a 1-week free trial or a one-time purchase. Everything you already set up keeps working for free
• New: Calarmi in Brazilian Portuguese
• Fixed: permission prompts (calendar, contacts, microphone…) appeared in Spanish even when you used the app in English
• Invitations to alarms and countdowns come with a calarmi.mathyusolutions.com link, Calarmi's new website
```

Alemán:
```
• Calarm heißt jetzt Calarmi: leichter zu merken und auszusprechen. Deine Wecker, Countdowns und geteilten Wecker bleiben, wie sie sind
• Neues Symbol: ein Wecker, dessen Zeiger ein Häkchen bilden, mit Version für den Dunkelmodus
• Neu: Calarmi Plus, optional. Es bringt die Arcade-Aufgaben, eigene Töne aus der Dateien-App, unbegrenzte Countdowns und farbige App-Symbole, als Jahresabo mit 1 Woche gratis oder als Einmalkauf. Alles, was du schon eingerichtet hast, funktioniert weiter kostenlos
• Neu: Calarmi auf brasilianischem Portugiesisch
• Behoben: Berechtigungsabfragen (Kalender, Kontakte, Mikrofon …) erschienen auf Spanisch
• Einladungen zu Weckern und Countdowns kommen mit einem Link zu calarmi.mathyusolutions.com, der neuen Website von Calarmi
```

Portugués:
```
• O app agora se chama Calarmi.
• Ícone novo: um despertador com os ponteiros formando um check, com versão para o modo escuro.
• Calarmi em português.
• Calarmi Plus: desafios Arcade, seus próprios toques, contagens regressivas ilimitadas e ícones coloridos. Tudo o que você já usava continua funcionando.
• Os convites para alarmes e contagens regressivas chegam com um link de calarmi.mathyusolutions.com, o novo site do Calarmi.
```

## What's New (1.0.16)

Español:
```
• Calarm ahora se llama Calarmi: más fácil de recordar y de decir. Tus alarmas, cuentas regresivas y alarmas compartidas siguen igual
• Ícono nuevo: un despertador cuyas agujas forman un check, con versión para el modo oscuro
• Nuevo: Calarmi Plus, opcional. Suma los retos Arcade, tus propios tonos desde Archivos, cuentas regresivas sin límite e íconos de colores, con una suscripción anual con 1 semana gratis o un pago único. Lo que ya tenías configurado sigue funcionando sin pagar
• Nuevo: Calarmi en portugués de Brasil
• Corregido: los avisos de permisos (calendario, contactos, micrófono…) salían en español aunque usaras la app en inglés
```

Inglés:
```
• Calarm is now Calarmi: easier to remember and to say. Your alarms, countdowns and shared alarms stay the same
• New icon: an alarm clock whose hands make a check mark, with a Dark Mode version
• New: Calarmi Plus, optional. It adds Arcade challenges, your own tones from Files, unlimited countdowns and colored app icons, with a yearly subscription with a 1-week free trial or a one-time purchase. Everything you already set up keeps working for free
• New: Calarmi in Brazilian Portuguese
• Fixed: permission prompts (calendar, contacts, microphone…) appeared in Spanish even when you used the app in English
```

Alemán:
```
• Calarm heißt jetzt Calarmi: leichter zu merken und auszusprechen. Deine Wecker, Countdowns und geteilten Wecker bleiben, wie sie sind
• Neues Symbol: ein Wecker, dessen Zeiger ein Häkchen bilden, mit Version für den Dunkelmodus
• Neu: Calarmi Plus, optional. Es bringt die Arcade-Aufgaben, eigene Töne aus der Dateien-App, unbegrenzte Countdowns und farbige App-Symbole, als Jahresabo mit 1 Woche gratis oder als Einmalkauf. Alles, was du schon eingerichtet hast, funktioniert weiter kostenlos
• Neu: Calarmi auf brasilianischem Portugiesisch
• Behoben: Berechtigungsabfragen (Kalender, Kontakte, Mikrofon …) erschienen auf Spanisch
```

Portugués (pt-BR): ver «Novidades (1.0.16)» en la sección de Brasil.

## What's New (1.0.15)

Español:
```
• Nuevo: invita a tus amigos a una cuenta regresiva. Les llega un enlace por WhatsApp, Mensajes o donde quieras, y la ven en su Calarm con su foto o su emoji. Si le cambias la fecha, también cambia para ellos
• Nuevo: con la lista vacía, Calarm te propone alarmas para empezar (despertador, despertador con reto, pastilla y cumpleaños): un toque y ya está armada
• Nuevo: si Calarm no tiene permiso para programar alarmas, ahora te avisa arriba de la lista, con un botón para dárselo
• Corregido: el asistente entendía mal algunas fechas y horas: «este sábado 14» acababa en febrero, «de 2 a 4 y de 9 a 11» ponía la segunda a las 9 de la mañana, y una alarma de un solo día se repetía cada semana. A veces también mostraba código en vez de crear la alarma
```

Inglés:
```
• New: invite friends to a countdown. They get a link over WhatsApp, Messages or wherever you like, and see it in their Calarm with its photo or emoji. If you change the date, it changes for them too
• New: when your list is empty, Calarm suggests alarms to start with (wake up, wake up with a challenge, pill and birthday): one tap and it's set up
• New: if Calarm isn't allowed to schedule alarms, a warning at the top of the list now tells you, with a button to allow it
• Fixed: the assistant got some dates and times wrong: “this Saturday the 14th” ended up in February, “from 2 to 4 and from 9 to 11” set the second one for 9 in the morning, and a one-day alarm repeated every week. It also sometimes showed code instead of creating the alarm
```

Alemán:
```
• Neu: Lade Freunde zu einem Countdown ein. Sie bekommen einen Link per WhatsApp, Nachrichten oder wo du willst und sehen ihn in ihrem Calarm mit Foto oder Emoji. Änderst du das Datum, ändert es sich auch bei ihnen
• Neu: Ist deine Liste leer, schlägt Calarm Wecker für den Anfang vor (Aufwachen, Aufwachen mit Aufgabe, Tablette und Geburtstag): ein Tipp, und er ist eingerichtet
• Neu: Darf Calarm keine Wecker planen, sagt dir das jetzt ein Hinweis oben in der Liste, mit einer Taste, um es zu erlauben
• Behoben: Der Assistent stellte manche Wecker auf den falschen Tag oder die falsche Uhrzeit, wiederholte Wecker für einen einzigen Tag jede Woche und zeigte manchmal Code an, statt den Wecker anzulegen
```

## What's New (1.0.14)

Español:
```
• Nuevo: «Cuenta regresiva». Cuenta los días que faltan para un concierto, un viaje o un cumpleaños, con un emoji o una foto de fondo. Los cumpleaños y aniversarios pueden repetirse cada año, y si le pones hora también cuenta horas, minutos y segundos. Desde ahí puedes poner una alarma para ese día
• Nuevo: widgets para la pantalla de inicio y la pantalla bloqueada. «Cuenta regresiva» muestra los días que faltan para el evento que elijas, y «Próxima alarma» la siguiente que va a sonar (o las tres siguientes)
• Nuevo: botón «Nueva alarma» para el Centro de control, la pantalla bloqueada o el botón de Acción
• Nuevo: cuatro retos más para apagar la alarma, en el grupo Arcade: Vuelo, Ovejas, Cañón y Tirachinas
• Nuevo: las invitaciones se envían por donde quieras (WhatsApp, Mensajes, Instagram…), ya no solo por SMS
• Corregido: en las alarmas compartidas salía «Alguien» en lugar del nombre de la persona
```

Inglés:
```
• New: “Countdown”. Count the days until a concert, a trip or a birthday, with an emoji or a background photo. Birthdays and anniversaries can repeat every year, and if you add a time it also counts the hours, minutes and seconds. From there you can set an alarm for that day
• New: widgets for your Home Screen and Lock Screen. “Countdown” shows the days left until the event you choose, and “Next alarm” shows the next one that will ring (or the next three)
• New: a “New alarm” button for Control Center, the Lock Screen or the Action button
• New: four more wake-up challenges in the Arcade group: Flight, Sheep, Cannon and Slingshot
• New: send invitations wherever you like (WhatsApp, Messages, Instagram…), not just by text message
• Fixed: shared alarms showed “Someone” instead of the person's name
```

Alemán:
```
• Neu: „Countdown“. Zähle die Tage bis zu einem Konzert, einer Reise oder einem Geburtstag, mit einem Emoji oder einem Hintergrundfoto. Geburtstage und Jahrestage können sich jedes Jahr wiederholen, und mit Uhrzeit zählt er auch Stunden, Minuten und Sekunden. Von dort aus kannst du einen Wecker für diesen Tag stellen
• Neu: Widgets für den Home-Bildschirm und den Sperrbildschirm. „Countdown“ zeigt die Tage bis zum Ereignis deiner Wahl, „Nächster Wecker“ den nächsten, der klingelt (oder die nächsten drei)
• Neu: eine Taste „Neuer Wecker“ für das Kontrollzentrum, den Sperrbildschirm oder die Aktionstaste
• Neu: vier weitere Aufgaben zum Ausschalten in der Gruppe Arcade: Flug, Schafe, Kanone und Steinschleuder
• Neu: Einladungen verschickst du, wo du willst (WhatsApp, Nachrichten, Instagram …), nicht mehr nur per SMS
• Behoben: Bei geteilten Weckern stand „Jemand“ statt des Namens der Person
```

## What's New (1.0.13)

Español:
```
• Nuevo: «Reto para apagar». Elige un juego para cada alarma y no se apagará hasta que lo resuelvas: cálculo, memoria, ordenar números, parejas, colores, encontrar el distinto, escribir una frase, sacudir el teléfono, caminar, un laberinto que se juega inclinando el iPhone, atrapar objetivos o escanear un código que dejes lejos de la cama. Si la detienes sin resolverlo, vuelve a sonar
• Nuevo: la pestaña Calendario ahora enseña el mes completo, con tus alarmas y los eventos de tu calendario marcados en cada día. Toca un día para ver qué tienes, o el + para crear una alarma en esa fecha
• Nuevo: en Ajustes puedes activar «Guardar mis alarmas en el Calendario»: Calarm crea un calendario propio en tu app Calendario con una entrada por cada alarma, que se actualiza sola cuando la cambias o la borras
• Nuevo: si quien te compartió una alarma le cambia la hora o la borra, te llega una notificación
• Nuevo: al abrir una invitación ves que la alarma se está agregando, y te avisa en cuanto ya está en tu lista
• Corregido: los eventos de tu calendario no aparecían en Calarm, porque la app nunca te pedía permiso para leerlo. Ahora te lo pide al abrirla
• Corregido: una alarma compartida que su dueño borraba seguía sonando en tu iPhone
• Corregido: algunas alarmas compartidas aparecían repetidas, y las invitaciones que borrabas podían volver
• Corregido: si borrabas una alarma que te compartieron, quien te la compartió te seguía viendo como unido
• Corregido: los cambios que haces con el asistente, y las alarmas que borras desde la pantalla de edición, ahora también llegan a las personas con quienes las compartes
• Corregido: si al pedirle a Siri que abra Calarm se abrían las alarmas del Reloj, ahora puedes decir «Cal Alarm»
```

Inglés:
```
• New: “Wake-up challenge”. Pick a game for each alarm and it won't turn off until you solve it: math, memory, number order, pairs, colors, odd one out, typing a sentence, shaking your phone, walking, a maze you play by tilting your iPhone, catching targets, or scanning a code you leave far from your bed. Stop it without solving and it rings again
• New: the Calendar tab now shows the whole month, with your alarms and your calendar events marked on each day. Tap a day to see what's on, or + to create an alarm on that date
• New: in Settings you can turn on “Save my alarms to Calendar”: Calarm creates its own calendar in your Calendar app with an entry for every alarm, kept up to date when you change or delete it
• New: if someone who shared an alarm with you changes its time or deletes it, you get a notification
• New: when you open an invitation you see the alarm being added, and you're told as soon as it's on your list
• Fixed: your calendar events didn't show up in Calarm, because the app never asked for permission to read your calendar. Now it asks when you open it
• Fixed: a shared alarm its owner deleted kept ringing on your iPhone
• Fixed: some shared alarms showed up twice, and invitations you deleted could come back
• Fixed: if you deleted an alarm someone shared with you, they still saw you as joined
• Fixed: changes you make with the assistant, and alarms you delete from the edit screen, now also reach the people you share them with
• Fixed: if asking Siri to open Calarm opened the Clock app's alarms instead, you can now say "Cal Alarm"
```

Alemán:
```
• Neu: „Aufgabe zum Ausschalten“. Wähle für jeden Wecker ein Spiel, und er geht erst aus, wenn du es gelöst hast: Rechnen, Gedächtnis, Zahlen ordnen, Paare, Farben, das Andere finden, einen Satz tippen, das iPhone schütteln, gehen, ein Labyrinth, das du durch Neigen des iPhones spielst, Ziele fangen oder einen Code scannen, den du weit weg vom Bett hinlegst. Stoppst du ihn, ohne zu lösen, klingelt er wieder
• Neu: Der Tab „Kalender“ zeigt jetzt den ganzen Monat, mit deinen Weckern und deinen Kalenderterminen an jedem Tag markiert. Tippe auf einen Tag, um zu sehen, was ansteht, oder auf +, um einen Wecker an diesem Datum anzulegen
• Neu: In den Einstellungen kannst du „Meine Wecker im Kalender speichern“ aktivieren: Calarm legt in deiner Kalender-App einen eigenen Kalender mit einem Eintrag pro Wecker an, der sich beim Ändern oder Löschen von selbst aktualisiert
• Neu: Wenn jemand, der einen Wecker mit dir teilt, die Uhrzeit ändert oder ihn löscht, bekommst du eine Mitteilung
• Neu: Wenn du eine Einladung öffnest, siehst du, dass der Wecker hinzugefügt wird, und erfährst sofort, wann er in deiner Liste ist
• Behoben: Die Termine aus deinem Kalender erschienen nicht in Calarm, weil die App nie um Zugriff auf deinen Kalender gebeten hat. Jetzt fragt sie beim Öffnen danach
• Behoben: Ein geteilter Wecker, den sein Besitzer gelöscht hatte, klingelte auf deinem iPhone weiter
• Behoben: Manche geteilten Wecker erschienen doppelt, und gelöschte Einladungen konnten zurückkommen
• Behoben: Wenn du einen Wecker gelöscht hast, den jemand mit dir teilt, wurdest du dort weiterhin als beigetreten angezeigt
• Behoben: Änderungen über den Assistenten und Wecker, die du im Bearbeiten-Bildschirm löschst, erreichen jetzt auch die Personen, mit denen du sie teilst
• Behoben: Wenn Siri beim Öffnen von Calarm stattdessen die Wecker der Uhr-App öffnete, kannst du jetzt „Cal Alarm" sagen
```

## What's New (1.0.12)

Español:
```
• Nuevo: las invitaciones a una alarma muestran su nombre y su hora en la vista previa, en WhatsApp, Mensajes o donde las compartas
• Nuevo: si quien recibe la invitación todavía no tiene Calarm, el enlace le lleva a una página con la alarma y el botón para descargarla, no a un enlace de iCloud sin salida
```

Inglés:
```
• New: alarm invitations now show the alarm's name and time in the link preview, in WhatsApp, Messages or wherever you share them
• New: if the person you invite doesn't have Calarm yet, the link takes them to a page with the alarm and a button to download it, instead of a dead-end iCloud link
```

Alemán:
```
• Neu: Einladungen zu einem Wecker zeigen jetzt Namen und Uhrzeit in der Linkvorschau – in WhatsApp, Nachrichten oder wo auch immer du sie teilst
• Neu: Wer eine Einladung bekommt und Calarm noch nicht hat, landet auf einer Seite mit dem Wecker und einem Button zum Herunterladen – statt auf einem iCloud-Link ohne Ausweg
```

## What's New (1.0.11)

Español:
```
• Nuevo: "Aviso por defecto" en Ajustes. Elige con cuánta anticipación quieres que suenen tus alarmas —de 5 minutos a una semana antes— y cada evento de tu calendario lo usa sin que tengas que entrar uno por uno
• Nuevo: elige qué calendarios mira Calarm. Los del trabajo sí, el compartido de casa no, o como prefieras
• Nuevo: "Solo eventos a los que asisto" deja sin alarma los eventos que rechazaste y los que son de otra persona
• Nuevo: cuenta regresiva antes de que suene la alarma, en la Isla Dinámica y en la pantalla bloqueada
```

Inglés:
```
• New: "Default alert" in Settings. Choose how far ahead your alarms should ring — from 5 minutes to a week before — and every event in your calendar uses it, with no need to open them one by one
• New: choose which calendars Calarm watches. Work ones yes, the shared home one no, or however you like
• New: "Only events I'm attending" leaves without an alarm the events you declined and the ones that belong to someone else
• New: a countdown before the alarm rings, in the Dynamic Island and on the Lock Screen
```

Alemán:
```
• Neu: „Default alert" in den Einstellungen. Lege fest, wie lange im Voraus deine Wecker klingeln sollen – von 5 Minuten bis zu einer Woche – und jeder Termin in deinem Kalender übernimmt es, ohne dass du sie einzeln öffnen musst
• Neu: Wähle aus, welche Kalender Calarm beobachtet. Die vom Beruf ja, den gemeinsamen zu Hause nicht – oder wie du magst
• Neu: „Only events I'm attending" lässt Termine ohne Wecker, die du abgesagt hast oder die jemand anderem gehören
• Neu: ein Countdown, bevor der Wecker klingelt – in der Dynamic Island und auf dem Sperrbildschirm
```

## What's New (1.0.10)

Español:
```
• Corregido: al guardar una alarma sin ponerle nombre, el editor se cerraba sin crear nada y sin decir por qué. Ahora te pide el nombre y no se pierde lo que ya habías configurado
• El calendario se cierra solo al elegir el día, en vez de quedarse abierto tapando el resto
• Si la fecha ya pasó, la alarma te avisa de que no va a sonar
• Corregido: pedirle al asistente "una alarma a las 9" de noche la ponía para hoy —una hora que ya pasó— en vez de para mañana
```

Inglés:
```
• Fixed: saving an alarm without a name closed the editor without creating anything, and without saying why. Now it asks you for the name and keeps what you had set up
• The calendar closes itself when you pick a day, instead of staying open over everything else
• If the date has already passed, the alarm now warns you that it won't ring
• Fixed: asking the assistant for "an alarm at 9" late at night set it for today — an hour that had already gone by — instead of tomorrow
```

Alemán:
```
• Behoben: Beim Speichern eines Weckers ohne Namen schloss sich der Editor, ohne etwas anzulegen und ohne zu sagen, warum. Jetzt fragt er nach dem Namen und behält, was du eingestellt hast
• Der Kalender schließt sich von selbst, sobald du einen Tag auswählst, statt alles Weitere zu verdecken
• Liegt das Datum in der Vergangenheit, weist der Wecker jetzt darauf hin, dass er nicht klingeln wird
• Behoben: "Wecker um 9" spät abends legte der Assistent auf heute — eine Uhrzeit, die schon vorbei war — statt auf morgen
```

---

## Histórico de la ficha (hasta 1.0.7)

Lo de abajo es lo que estuvo publicado antes de la ficha de 1.0.8. Se conserva para no
re-anunciar features en las notas de versiones siguientes.

### Nombre y keywords hasta 1.0.7
- es-MX: `Calarm: Alarmas inteligentes` / `Cumpleaños, eventos y avisos` /
  `alarma, cumpleaños, recordatorio, aniversario, evento, calendario, equipos, reunión, recurrente`
- en-US: `Calarm: Smart Alarms` / `Birthdays, events & reminders` /
  `alarm,birthday,reminder,anniversary,event,calendar,teams,meeting,recurring,smart`

## What's New (versión inicial)
```
Primera versión de Calarm:

• Alarmas con foto o icono para cumpleaños, aniversarios y eventos
• Recurrencias avanzadas: cada N días/semanas/meses/años
• Hasta 3 avisos por evento del calendario
• Botón "Ir" que abre Maps cuando suena la alarma
• Detección automática de reuniones de Teams
```

## What's New (1.0.3)

Español:
```
• Reuniones: el botón "Unirse" ahora funciona con Microsoft Teams, Zoom y Google Meet, y siempre abre el enlace correcto
• Siri en español e inglés: di "Pon una alarma en Calarm" o "Set an alarm in Calarm"
• Personas de confianza: comparte tu lista para que alguien más te ayude a administrar tus alarmas
• Categorías personalizadas con color e icono propios
• Nuevo selector de emojis para el icono de tus alarmas
• Editor de alarmas renovado y más fácil de usar
• Mejoras de estabilidad: las alarmas eliminadas ya no vuelven a sonar
```

Inglés:
```
• Meetings: the "Join" button now works with Microsoft Teams, Zoom and Google Meet, and always opens the right link
• Siri in English and Spanish: say "Set an alarm in Calarm" or "Pon una alarma en Calarm"
• Trusted helpers: share your list so someone else can help manage your alarms
• Custom categories with their own color and icon
• New emoji picker for your alarm icons
• Stability fixes: deleted alarms no longer ring again
```

## What's New (1.0.4) — publicado

> Copiado desde App Store Connect vía API. Sirve de referencia para no repetir
> features en versiones siguientes: 1.0.4 ya anunció personas de confianza,
> varios horarios por alarma, el buscador de emojis, los avisos en la pantalla
> principal y las mejoras de traducción al inglés.

Español:
```
• NUEVO — Personas de confianza: permite que alguien de confianza (tu pareja, un familiar, tu asistente) vea y administre todas tus alarmas desde su teléfono. Lo que programen suena en tu iPhone. La invitación llega por Mensajes con un simple enlace y puedes revocar el acceso cuando quieras.
• Varios horarios por alarma: una misma alarma ahora puede sonar en días y horas distintos (por ejemplo, lunes a las 5 p. m. y sábado a las 11 a. m.).
• Nuevo selector de emojis: busca entre todos los emojis por nombre o categoría para personalizar el icono de tus alarmas.
• Avisos más simples: agrega, cambia o quita todos los avisos de una alarma directamente en su pantalla principal, sin menús ocultos.
• Mejoras de traducción al inglés y correcciones visuales en el editor.
```

## What's New (1.0.5)

Español:
```
• Enciende o apaga cada alarma con un switch en la lista, sin abrir el editor
• El editor guarda solo: se fueron Guardar y Cancelar, ahora basta con "Listo"
• Detén la alarma que está sonando desde la Live Activity o la Isla Dinámica, sin desbloquear el iPhone
• Lista rediseñada: la hora al frente con el día al lado y las etiquetas alineadas bajo el título
• En una lista compartida, cada persona puede ponerse sus propios avisos sin cambiar los de los demás
• El selector de fecha se oculta cuando la recurrencia ya fija los días
• Corregido: al pedirle a la IA "pon mi daily todos los lunes", la alarma quedaba diaria en vez de semanal
```

Inglés:
```
• Turn each alarm on or off with a switch right in the list, without opening the editor
• The editor now saves on its own: Save and Cancel are gone, just tap "Done"
• Stop a ringing alarm straight from the Live Activity or Dynamic Island, without unlocking your iPhone
• Redesigned list: the time leads with the day beside it and the labels lined up under the title
• On a shared list, each person can set their own alerts without changing anyone else's
• The date picker is hidden when the recurrence already fixes the days
• Fixed: asking the AI for "my daily standup every Monday" created a daily alarm instead of a weekly one
```

## What's New (1.0.6)

Español:
```
• Las alarmas que ya pasaron dejan de aparecer como activadas: su interruptor se muestra apagado, con la etiqueta "Vencida" y la fecha en que sonaron
• La sección que las agrupa ahora se llama "Vencidas", en vez de "Sin próxima fecha"
```

Inglés:
```
• Alarms that already went off no longer show as enabled: their switch appears off, labeled "Expired" along with the date they rang
• The section that groups them is now called "Expired" instead of "No next date"
```

## What's New (1.0.7)

Español:
```
• Elige cómo suena cada alarma: seis tonos nuevos (Campana, Marimba, Radar, Arpegio, Pulso y Arpa), y cada alarma puede tener el suyo o seguir el predeterminado de Ajustes
• Importa tu propio audio desde Archivos y úsalo como tono de alarma
• Corregido: al renombrar una alarma, las que ya estaban programadas seguían sonando con el nombre anterior — también en el Apple Watch
```

Inglés:
```
• Choose how each alarm sounds: six new tones (Chime, Marimba, Radar, Arpeggio, Pulse and Harp), and every alarm can use its own or follow the default from Settings
• Import your own audio from Files and use it as an alarm tone
• Fixed: renaming an alarm left the already-scheduled ones ringing with the old name — on Apple Watch too
```

---

## Privacy

### Privacy Practices (App Store Connect → App Privacy)

| Categoría | Recolectamos | Para qué | Asociado al usuario | Tracking |
|---|---|---|---|---|
| Contact Info | **Name** (desde 1.0.18) | App Functionality: el nombre que la persona escribe (o da «Continuar con Apple») para que quienes comparten con ella la vean en «Personas» / «Compartido por». Se guarda en la base pública de CloudKit de la app (`CalarmPersonName`). **Hay que declararlo en App Store Connect → App Privacy.** | Sí | No |
| Health & Fitness | No | — | — | — |
| Financial Info | No | — | — | — |
| Location | No | — | — | — |
| Sensitive Info | No | — | — | — |
| Contacts | No | — | — | — |
| User Content | **Photos** | Mostrar foto en alarma de un recordatorio creado por el usuario. Almacenadas localmente en el dispositivo. | No | No |
| Browsing History | No | — | — | — |
| Search History | No | — | — | — |
| Identifiers | No | — | — | — |
| Purchases | No | — | — | — |
| Usage Data | No | — | — | — |
| Diagnostics | No | — | — | — |
| Other Data | **Calendar events (read)** | Detectar reuniones para programar alarmas. No se almacenan fuera del dispositivo. | No | No |

> Cuando agreguemos iCloud sync: actualizar a "User Content → stored in iCloud private database (Apple). End-to-end encrypted."

### Lo compartido pasa a Firebase (1.1, rama `firebase-sharing`) — revisar App Privacy ANTES de enviar

Desde la 1.1 las alarmas y cuentas regresivas **compartidas** y las personas de confianza viven en
Firebase (proyecto `calarmi`, Firestore en `nam5`, Google como proveedor), para compartir con Android
(contrato: `calarmi-firebase/DESIGN.md`). Las alarmas propias NO cambian: siguen solo en el
teléfono + iCloud privado. **La cuenta es obligatoria** (DESIGN.md › «Identidad»): la primera
pantalla pide «Continuar con Apple», «Continuar con Google» o correo y contraseña, también a quien
actualiza desde la 1.0.19. Ya no hay sesiones anónimas. No hay Analytics ni Crashlytics (no van en
el binario).

Qué se guarda en Firebase y qué hay que declarar en App Store Connect → App Privacy (todo
**App Functionality**, **asociado al usuario** —su uid—, **sin tracking**):

| Categoría (ASC) | Dato | Dónde | Cambio respecto a 1.0.19 |
|---|---|---|---|
| Contact Info → **Name** | El nombre de la cuenta (de Apple, Google o el que escribe al crearla; se cambia en Ajustes › Cuenta) | Perfil de Firebase Auth, `users/{uid}.name`, `members`/`helpers` de cada share o lista, `ownerName` de sus invitaciones | Ya declarado; ahora también en servidores de Google (Firebase), no solo en CloudKit |
| Contact Info → **Email Address** | El correo de la cuenta (el de Apple puede ser un relé) | Solo Firebase Auth: nunca en Firestore ni a la vista de otros | **Nuevo: declarar** |
| Identifiers → **User ID** | uid de Firebase Auth | `users/{uid}`, `memberUids`, `helperUids`, `updatedBy` | **Nuevo: declarar** (de todos) |
| Identifiers → **Device ID** | Token de push de FCM (e ID de instalación de Firebase) | `users/{uid}.tokens` | **Nuevo: declarar** |
| User Content → **Photos or Videos** | La foto de una alarma o cuenta compartida (JPEG ≤ 1080 px; miniatura ≤ 60 KB en la invitación) | `shares/{id}/photo/current`, `invites/{token}.photo`, `delegations/{uid}/reminders` | **Cambia**: antes solo local / iCloud; ahora sale del dispositivo si se comparte |
| User Content → **Other User Content** | Título, notas, fechas, repetición, avisos, categoría, ícono, reto y tono de lo compartido; idioma y zona horaria de la vista previa | `shares/{id}`, `invites/{token}`, `delegations/{uid}/reminders` | **Nuevo: declarar** |

- La invitación (`invites/{token}`) la puede leer cualquiera que tenga el enlace (como el enlace
  público de iCloud), y la web la usa para la vista previa: título, fecha, nombre de quien invita y
  miniatura.
- Al dejar de compartir o borrar, el share, su foto y la invitación (revocada) se borran; al salir,
  la persona se quita de `members`. **Borrar la cuenta** está en Ajustes › Cuenta (lo exige la App
  Store): con Apple revoca su token y la función `deleteAccount` borra lo compartido, `users/{uid}`
  y el usuario; las alarmas del teléfono se quedan.
- Revisión de la App Store: con la cuenta obligatoria hay que dar a App Review una cuenta de
  prueba (correo y contraseña) en App Store Connect → App Review Information.
- **Política de privacidad (web)**: añadir Firebase/Google como encargado del tratamiento de lo
  compartido, los datos de la tabla, que la invitación es legible con el enlace y cómo pedir el
  borrado.
- Mientras queden participantes en un `CKShare` viejo, el dueño sigue escribiendo también en CloudKit
  (base compartida de Apple), así que la fila de CloudKit no desaparece todavía.

### Privacy Policy URL
- Sugerencia: hosteado en GitHub Pages o Notion. URL ejemplo: `https://calarm.mathyusolutions.com/privacy`
- Contenido mínimo: qué se accede (calendario, fotos, AlarmKit), dónde se guarda (local), que no hay servidor ni tracking.
- 1.1: ya hay servidor para lo compartido (Firebase); ver la sección anterior.

---

## Marketing

### Promotional Text (170 char, editable sin re-revisión de App)

**Publicado el 2026-11-10 sobre 1.0.14** (los tres locales, por API). El anterior («No es
solo para despertarte…») no nombraba los retos para despertar ni la cuenta regresiva, que
son lo nuevo y lo que más distingue a Calarm de otro despertador. **Al crear 1.0.15 hay que
volver a PATCHearlo:** `POST /v1/appStoreVersions` deja el texto promocional vacío.

es-MX (167 char):
```
Nuevo: retos para despertar. Resuelve un cálculo, un juego de memoria o un nivel arcade para apagar la alarma y no volver a dormirte. Y cuentas regresivas con widgets.
```

en-US (164 char):
```
New: wake-up challenges. Solve a math problem, a memory game or an arcade level to turn the alarm off, so you stop sleeping through it. Plus countdowns and widgets.
```

de-DE (163 char):
```
Neu: Weck-Challenges. Löse eine Rechenaufgabe, ein Memory oder ein Arcade-Level, um den Wecker auszuschalten – nie wieder verschlafen. Dazu Countdowns und Widgets.
```

Anterior (el que estaba publicado en 1.0.14 hasta el 2026-11-10):
```
No es solo para despertarte: pastillas, cumpleaños, citas, pagos y turnos. Suena fuerte aunque el iPhone esté en silencio, bloqueado o en Enfoque.
```
```
Not just for waking up: meds, birthdays, appointments, bills and shifts. Rings loud even when your iPhone is silent, locked or in Focus.
```

Anterior (los tonos) — español (104 char):
```
Ahora eliges cómo suena cada alarma: seis tonos nuevos, o tu propio audio importado desde Archivos.
```

Inglés (91 char):
```
Now you choose how each alarm sounds: six new tones, or your own audio imported from Files.
```

Anterior (1.0.6, publicado):
```
Las alarmas que ya sonaron dejan de verse como activadas: ahora salen apagadas, marcadas como vencidas y con la fecha en que sonaron.
```
```
Alarms that already rang no longer look enabled: they now show as off, marked expired, with the date they rang.
```

Anterior (1.0.5, publicado):
```
Enciende o apaga cada alarma desde la lista, y detén la que está sonando desde la Isla Dinámica. Ahora el editor guarda solo.
```
```
Turn any alarm on or off right from the list, and stop the one that's ringing from the Dynamic Island. The editor now saves on its own.
```

Anterior (1.0.4, publicado):
```
Alarmas que suenan aunque tu iPhone esté en silencio. Nuevo: personas de confianza que administran tus alarmas, varios horarios por alarma y buscador de emojis.
```
```
Alarms that ring even when your iPhone is silent. New: trusted helpers who manage your alarms, multiple schedules per alarm, and a searchable emoji picker.
```

Anterior (1.0.3):
```
Alarmas que suenan aunque tu iPhone esté en silencio. Ahora con comandos de Siri y botón para unirte a tus reuniones de Teams, Zoom y Google Meet.
```
```
Alarms that ring even when your iPhone is silenced. Now with Siri commands and a join button for your Teams, Zoom and Google Meet meetings.
```

Anterior (1.0.0):
```
Alarmas inteligentes que suenan aunque tu iPhone esté en silencio. Cumpleaños recurrentes, recordatorios y eventos del calendario en una sola app.
```

### URL del soporte
- Email: `xmathyu@gmail.com` (o crear `support@calarm.app`)
- O issue tracker: `https://github.com/xMathyu/Calarm/issues`

---

## Screenshots requeridos

Mínimo: iPhone 6.7" (1290x2796) y iPhone 6.5" (1284x2778). Apple acepta el mismo set para tamaños cercanos.

**Sugerencia de 5 screenshots:**

1. **Lista de alarmas** con grupos Hoy/Mañana/Esta semana — muestra recordatorios variados con fotos y categorías
2. **Editor de un cumpleaños** — foto, recurrencia anual, aviso 1 día antes
3. **Pantalla de detalle de evento del calendario** con 3 avisos configurados y botón Ir
4. **Alarma sonando** (simulación) — pantalla completa con foto + botones Detener / Ir
5. **Vista de Ajustes** mostrando el toggle de Teams + diagnóstico

> Generables desde el simulador con `Cmd+S` o herramientas como [Rotato](https://rotato.app) o [Mockuuups Studio](https://mockuuups.studio) para mockups con marco de iPhone.

---

## TestFlight (antes de App Store público)

1. Apple Developer → App Store Connect → My Apps → `+` → New App
2. Bundle ID: `MathyuSolutions.Calarm`
3. SKU: `calarm-ios-001`
4. Subir build con Archive → Distribute App → TestFlight
5. Agregar testers internos (hasta 100 cuentas Apple ID, sin review)
6. Para externos: review rápida (~24h) y hasta 10,000 testers vía link público

> Para probar el sharing de Fase B (CloudKit), todos los testers necesitan TestFlight + iCloud activo.
