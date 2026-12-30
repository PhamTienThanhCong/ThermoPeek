import Foundation

extension Strings {
    // "Processeur" for the CPU, as in Apple's Activity Monitor.
    static let french = Strings(
        languageName: "Français",
        cpuTemperature: "Température du processeur",
        levels: [.cool: "Frais", .warm: "Tiède", .hot: "Chaud", .critical: "Très chaud"],
        advice: [
            .cool: "Tout va bien.",
            .warm: "Normal pour un Mac qui travaille.",
            .hot: "Votre Mac travaille dur, mais sans risque.",
            .critical: "Il tourne à plein régime, mais sans risque.\nFermez quelques apps pour le refroidir.",
        ],
        slowedDown: "Votre Mac ralentit pour se refroidir.\nEssayez de fermer les apps gourmandes.",
        reading: "Lecture des capteurs…",
        noTemperature: "ThermoPeek ne peut pas encore lire la température du processeur de ce Mac.",
        lastTenMinutes: "10 dernières minutes",
        hottestCore: "Cœur le plus chaud",
        noReading: "aucune mesure pour l’instant",
        names: [
            .cpu: Name(title: "Température du processeur", short: "CPU"),
            .gpu: Name(title: "Graphisme", detail: "GPU", short: "GPU"),
            .ssd: Name(title: "Stockage", detail: "SSD", short: "SSD"),
            .battery: Name(
                title: "Batterie", short: "BAT",
                levels: [.cool: "Fraîche", .warm: "Tiède", .hot: "Chaude", .critical: "Très chaude"]),
            .fan: Name(title: "Ventilateur", short: "VENT"),
            .cpuLoad: Name(title: "Charge processeur", detail: "CPU", short: "CPU"),
            .memory: Name(title: "Mémoire utilisée", detail: "RAM", short: "RAM"),
        ],
        fanStopped: "À l’arrêt",
        rpm: "tr/min",
        pin: "Afficher dans la barre des menus",
        unpin: "Retirer de la barre des menus",
        pinLimit: "3 valeurs maximum",
        pinHint: "Épinglez une valeur pour l’afficher dans la barre des menus.",
        openPanel: "Cliquez pour voir les détails",
        settings: "Réglages",
        quit: "Quitter",
        back: "Retour",
        unit: "Unité de température",
        launchAtLogin: "Ouvrir avec la session",
        launchNeedsApproval: "En attente de votre accord dans Réglages\u{00A0}Système, sous «\u{00A0}Ouverture\u{00A0}».",
        launchFailed: "macOS n’a pas accepté la modification. Veuillez réessayer.",
        needsBundle: "Ne fonctionne que dans l’app installée.",
        alert: "Me prévenir si le processeur est très chaud",
        alertDenied: "macOS bloque les notifications de ThermoPeek.",
        alertUnanswered: "ThermoPeek n’a pas encore l’autorisation de vous envoyer des notifications.",
        allow: "Autoriser les notifications",
        openSystemSettings: "Ouvrir Réglages\u{00A0}Système",
        language: "Langue",
        systemLanguage: "Système",
        alertTitleFormat: "Le processeur est très chaud\u{00A0}: %@",
        alertBody: "Fermer les apps gourmandes aidera votre Mac à refroidir.",
        colon: "\u{00A0}: ",
        locale: Locale(identifier: "fr_FR")
    )
}
