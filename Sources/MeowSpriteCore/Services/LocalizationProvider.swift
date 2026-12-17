import Foundation

public struct QuoteEntry: Identifiable, Equatable, Sendable {
    public let id: Int
    public let indonesian: String
    public let english: String

    public func text(for language: AppLanguage) -> String {
        language == .indonesian ? indonesian : english
    }
}

public enum LocalizationProvider {
    public static func text(_ key: String, language: AppLanguage) -> String {
        let entry = dictionary[key]
        switch language {
        case .indonesian: return entry?.id ?? key
        case .english: return entry?.en ?? key
        }
    }

    public static func randomQuote(language: AppLanguage, index: Int? = nil) -> String {
        guard !dailyQuotes.isEmpty else { return "" }
        let idx = index.map { abs($0) % dailyQuotes.count } ?? Int.random(in: 0..<dailyQuotes.count)
        return dailyQuotes[idx].text(for: language)
    }

    public static func randomMeowReaction(catName: String, language: AppLanguage, seed: Int? = nil) -> String {
        let list = language == .indonesian ? indonesianReactions : englishReactions
        let idx = seed.map { abs($0) % list.count } ?? Int.random(in: 0..<list.count)
        return list[idx].replacingOccurrences(of: "{name}", with: catName)
    }

    private static let indonesianReactions: [String] = [
        "Meow~ Halo! {name} siap menemani hari kamu! 🐾",
        "Prrr... Enak banget dielus! 💕",
        "Meow! Jangan lupa istirahat sebentar ya~ ✨",
        "Hihi, kursornya gerak-gerak kayak mainan bulu! 🪶",
        "Meow~ Kasih snack ikan dong! 🐟",
        "Semangat kerjanya ya, {name} dukung dari layar! 🌟"
    ]

    private static let englishReactions: [String] = [
        "Meow~ Hi there! {name} is here to keep you company! 🐾",
        "Purrr... That feels so cozy! 💕",
        "Meow! Don't forget to take a short breather~ ✨",
        "Hehe, your cursor moves like a feather toy! 🪶",
        "Meow~ Any fishy treats today? 🐟",
        "You've got this! {name} is cheering for you! 🌟"
    ]

    public static let dailyQuotes: [QuoteEntry] = [
        QuoteEntry(id: 1, indonesian: "Langkah kecil tiap hari tetap membawa kamu lebih dekat ke tujuan. Semangat, Meow! 🐾", english: "Small steps every day still move you closer to your goal. Keep going, Meow! 🐾"),
        QuoteEntry(id: 2, indonesian: "Seperti kucing yang selalu mendarat dengan kaki, kamu juga pasti bisa melewati tantangan hari ini! ✨", english: "Like a cat who always lands on its paws, you've got everything you need for today! ✨"),
        QuoteEntry(id: 3, indonesian: "Istirahat bukan berarti menyerah — kucing saja tidur siang biar tetap lincah! 😴", english: "Rest isn't quitting — even cats take naps to stay sharp and agile! 😴"),
        QuoteEntry(id: 4, indonesian: "Fokus satu hal dalam satu waktu. Pelan-pelan tapi pasti selesai! 🎯", english: "Focus on one task at a time. Steady progress always wins! 🎯"),
        QuoteEntry(id: 5, indonesian: "Kamu sudah hebat bisa sampai sejauh ini. Jangan lupa tersenyum hari ini! 😊", english: "You've already come so far. Don't forget to smile today! 😊"),
        QuoteEntry(id: 6, indonesian: "Minum air dulu, tarik napas panjang, lalu lanjut taklukkan daftar tugasmu! 💧", english: "Take a sip of water, breathe deeply, and conquer your next task! 💧"),
        QuoteEntry(id: 7, indonesian: "Kesempurnaan bukan tujuan utama — progres hari ini jauh lebih berharga. 🌟", english: "Perfection isn't the goal — today's progress is what matters most. 🌟"),
        QuoteEntry(id: 8, indonesian: "Peregangan sebentar yuk! Bahu rileks, pikiran pun lebih jernih. 🧘", english: "Time for a quick stretch! Relaxed shoulders bring a clearer mind. 🧘"),
        QuoteEntry(id: 9, indonesian: "Setiap error adalah petunjuk menuju solusi yang lebih kuat. Semangat ngoding! 💻", english: "Every bug is just a clue leading to a stronger solution. Happy building! 💻"),
        QuoteEntry(id: 10, indonesian: "Jadilah penasaran seperti kucing — hal baru selalu menyenangkan untuk dipelajari! 🔍", english: "Stay curious like a cat — there's always something delightful to discover! 🔍"),
        QuoteEntry(id: 11, indonesian: "Hari yang baik dimulai dari pikiran yang tenang dan hati yang bersyukur. ☀️", english: "A great day begins with a calm mind and a grateful heart. ☀️"),
        QuoteEntry(id: 12, indonesian: "Kalau terasa berat, bagi jadi bagian kecil lalu selesaikan satu per satu. 🐾", english: "When a task feels big, split it into paw-sized steps and take them one by one. 🐾"),
        QuoteEntry(id: 13, indonesian: "Jangan lupa apresiasi usaha kecilmu hari ini — kamu layak bangga! 🎉", english: "Celebrate your small wins today — you deserve to be proud! 🎉"),
        QuoteEntry(id: 14, indonesian: "Kucing tidak terburu-buru, tapi selalu tepat waktu saat makan. Jaga ritmemu ya! ⏰", english: "Cats never rush, yet they're always on time for treats. Keep your healthy pace! ⏰"),
        QuoteEntry(id: 15, indonesian: "Kamu melakukan yang terbaik hari ini, dan itu sudah sangat luar biasa! 💕", english: "You're doing your best today, and that is truly wonderful! 💕")
    ]

    private static let dictionary: [String: (id: String, en: String)] = [
        "app.title": ("MeowSprite — Smart Desktop Cat", "MeowSprite — Smart Desktop Cat"),
        "tab.appearance": ("Kucing & Tampilan", "Cat & Appearance"),
        "tab.themes": ("Gerak & Smart Themes", "Movement & Themes"),
        "tab.notifications": ("Notifikasi Pintar", "Smart Notifications"),
        "tab.studio": ("Sprite Studio", "Sprite Studio"),
        "tab.poke": ("Poke Friends", "Poke Friends"),
        "action.focus.start": ("Mulai Fokus", "Start Focus"),
        "action.focus.stop": ("Stop Fokus", "Stop Focus"),
        "action.ghost": ("Mode Hantu", "Ghost Mode"),
        "action.hide": ("Sembunyikan", "Hide Cat"),
        "action.show": ("Tampilkan", "Show Cat"),
        "action.feed": ("Beri Snack Ikan", "Feed Fish Treat"),
        "action.laser": ("Mainan Laser", "Laser Toy Mode"),
        "action.settings": ("Pengaturan & Studio...", "Settings & Studio..."),
        "action.quit": ("Keluar MeowSprite", "Quit MeowSprite"),
        "action.snooze": ("Tunda 5m", "Snooze 5m"),
        "action.done": ("Selesai", "Done"),
        "notif.hydration.title": ("Waktunya Minum Air!", "Time to Hydrate!"),
        "notif.hydration.body": ("Meow~ Minum segelas air dulu biar tetap segar dan fokus! 💧", "Meow~ Drink a glass of water to stay fresh and focused! 💧"),
        "notif.stretch.title": ("Ayo Peregangan!", "Stretch Break!"),
        "notif.stretch.body": ("Berdiri sebentar, renggangkan bahu dan punggung kayak kucing ya! 🧘", "Stand up and do a big cat stretch for your shoulders and back! 🧘"),
        "notif.eyerest.title": ("Istirahat Mata 20-20-20", "20-20-20 Eye Rest"),
        "notif.eyerest.body": ("Lihat objek sejauh 6 meter selama 20 detik biar mata tidak lelah 👀", "Look at something 20 feet away for 20 seconds to rest your eyes 👀"),
        "notif.sleep.title": ("Waktunya Istirahat Malam", "Wind-Down Time"),
        "notif.sleep.body": ("Hoaaam~ Sudah malam nih, yuk mulai siap-siap tidur biar besok bugar! 🌙", "Yaaawn~ It's getting late. Time to wind down for a cozy night's rest! 🌙"),
        "notif.pomodoro.focusStart.title": ("Sesi Fokus Dimulai!", "Focus Session Started!"),
        "notif.pomodoro.focusStart.body": ("Ayo fokus bareng! Kucing sudah pakai kacamata belajarnya 🤓", "Let's focus together! Your cat has its study glasses on 🤓"),
        "notif.pomodoro.focusDone.title": ("Sesi Fokus Selesai! 🎉", "Focus Session Complete! 🎉"),
        "notif.pomodoro.focusDone.body": ("Hebat! Saatnya istirahat sebentar sebelum lanjut lagi!", "Awesome work! Take a well-earned short break!"),
        "notif.pomodoro.breakDone.title": ("Istirahat Selesai!", "Break Finished!"),
        "notif.pomodoro.breakDone.body": ("Siap lanjut fokus lagi? Meow~ 💪", "Ready for the next focus round? Meow~ 💪"),
        "notif.cpu.title": ("CPU Sedang Panas!", "High CPU Load!"),
        "notif.cpu.body": ("Hufft... CPU Mac kamu di atas batas (%d%%)! Kucing sampai kipas-kipas 🥵", "Phew... Your Mac's CPU is running hot (%d%%)! Fanning myself over here 🥵"),
        "notif.battery.low.title": ("Baterai Lemah!", "Low Battery!"),
        "notif.battery.low.body": ("Meow... Baterai tinggal %d%%. Colok charger dulu ya biar nggak kehabisan daya 🔌", "Meow... Battery is down to %d%%. Time to plug in the charger 🔌"),
        "notif.battery.charging.title": ("Sedang Mengisi Daya ⚡", "Charging Started ⚡"),
        "notif.battery.charging.body": ("Energi penuh segera datang! Baterai saat ini %d%%.", "Powering up! Current battery level is %d%%."),
        "notif.battery.full.title": ("Baterai Penuh 100%! 🔋", "Battery Full 100%! 🔋"),
        "notif.battery.full.body": ("Baterai sudah penuh! Kamu boleh cabut chargernya sekarang.", "Battery is fully charged! You can unplug now."),
        "notif.calendar.title": ("Jadwal Mendatang 📅", "Upcoming Event 📅"),
        "notif.alarm.title": ("Alarm Berbunyi! ⏰", "Alarm Ringing! ⏰"),
        "notif.quote.title": ("Quote Hari Ini ✨", "Daily Quote ✨"),
        "notif.weather.title": ("Update Cuaca", "Weather Update"),
        "notif.poke.title": ("Tamu Kucing Datang! 🐾", "Visiting Cat Friend! 🐾")
    ]
}
