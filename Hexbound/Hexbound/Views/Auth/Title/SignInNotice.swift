import SwiftUI

/// The ways into an account.
enum SignInWay: Equatable {
    case apple, google, email

    var name: String {
        switch self {
        case .apple: "Apple"
        case .google: "Google"
        case .email: "email"
        }
    }
}

/// What can go wrong on the way in, each with its own face and its own way out
/// (Art, 2026-12-27: "check that every screen is there: errors, every status and state").
enum SignInNotice: Equatable {
    /// The server can't be reached.
    case offline
    /// The server answered that it is broken.
    case server
    case limit(until: Date)
    /// The saved session is over.
    case signedOut
    case banned
    /// Apple or Google said no.
    case refused(SignInWay)
    /// The email belongs to an account that signs in another way.
    case taken
    /// Signed in, and the account has no hero.
    case noHero

    var art: NoticeArt {
        switch self {
        case .offline: .figure("empty-pigeon", margin: 0.044)
        case .server: .medal("dialog-medal-skull")
        case .limit, .taken: .figure("npc-chronicler-no")
        case .signedOut: .medal("icon-padlock")
        case .banned: .medal("settings-icon-tomb")
        case .refused: .medal("settings-icon-door")
        case .noHero: .figure("npc-chronicler", margin: 0.031)
        }
    }

    var title: String {
        switch self {
        case .offline: tr("No connection", "Нет связи")
        case .server: tr("Something broke on our side", "У нас что-то сломалось")
        case .limit: tr("Too many tries", "Слишком много попыток")
        case .signedOut: tr("You were signed out", "Вход сброшен")
        case .banned: tr("This account is closed", "Этот аккаунт закрыт")
        case .refused(let way): tr("\(way.name) didn't let you in", "\(way.name) не пустил")
        case .taken: tr("That email is taken", "Эта почта занята")
        case .noHero: tr("No hero here yet", "Здесь пока нет героя")
        }
    }

    var words: String {
        switch self {
        case .offline: tr("The game can't reach its server. Check your internet and try again.", "Игра не достаёт до сервера. Проверь интернет и попробуй ещё раз.")
        case .server: tr("It's not you. Your heroes are safe. Give it a minute and try again.", "Дело не в тебе. Герои целы. Подожди минуту и попробуй снова.")
        case .limit: tr("Wait a little, then try again. Nothing is lost.", "Подожди немного и попробуй снова. Ничего не пропало.")
        case .signedOut: tr("Sign in again and your hero is where you left him.", "Войди заново, и герой будет там, где ты его оставил.")
        case .banned: tr("It broke the rules of the game, so nobody can play on it. If you think that's a mistake, write to us.", "Он нарушил правила игры, поэтому играть на нём нельзя. Если это ошибка, напиши нам.")
        case .refused: tr("The sign-in didn't go through. Try again or pick another way.", "Вход не прошёл. Попробуй ещё раз или выбери другой способ.")
        case .taken: tr("It already has a hero. Log in with its password, or sign in the way you did the first time.", "На ней уже есть герой. Войди с её паролем или так, как входил в первый раз.")
        case .noHero: tr("This account is new. Make a hero, or try the way you signed in before.", "Этот аккаунт новый. Создай героя или попробуй войти так, как раньше.")
        }
    }

    var offersSupport: Bool { self == .server || self == .taken }
}

/// The picture over a card: somebody standing behind its upper edge, or a medal on it.
enum NoticeArt: Equatable {
    /// `margin`: the empty strip under the figure in its file, a part of its height.
    case figure(String, margin: CGFloat = 0)
    case medal(String)
}

struct NoticePicture: View {
    let art: NoticeArt
    /// How much of a figure stands above the card.
    var rise: CGFloat = 150

    var body: some View {
        switch art {
        case .figure(let name, let margin):
            Image(decorative: name)
                .resizable()
                .scaledToFit()
                .frame(height: rise)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 3)
                // Down to the card's edge.
                .offset(y: rise * margin)
                // Outside the card: it takes no room inside.
                .padding(.top, -LayoutConstants.spaceLG - rise)
        case .medal(let name):
            Image(decorative: name)
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 3)
                .padding(.top, -LayoutConstants.spaceLG - 52)
        }
    }

    /// Room the picture needs above its card.
    static func room(for art: NoticeArt, rise: CGFloat = 150) -> CGFloat {
        switch art {
        case .figure: rise
        case .medal: 52
        }
    }
}

/// A card that says one thing: a picture, a title, a sentence, then the ways out.
struct NoticeCard<Actions: View>: View {
    let art: NoticeArt
    var rise: CGFloat = 150
    let title: String
    let words: String
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            NoticePicture(art: art, rise: rise)
            Text(title)
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(words)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, LayoutConstants.spaceXS)
            actions()
        }
    }
}
