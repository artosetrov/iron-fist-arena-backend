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
        case .offline: "No connection"
        case .server: "Something broke on our side"
        case .limit: "Too many tries"
        case .signedOut: "You were signed out"
        case .banned: "This account is closed"
        case .refused(let way): "\(way.name) didn't let you in"
        case .taken: "That email is taken"
        case .noHero: "No hero here yet"
        }
    }

    var words: String {
        switch self {
        case .offline: "The game can't reach its server. Check your internet and try again."
        case .server: "It's not you. Your heroes are safe. Give it a minute and try again."
        case .limit: "Wait a little, then try again. Nothing is lost."
        case .signedOut: "Sign in again and your hero is where you left him."
        case .banned: "It broke the rules of the game, so nobody can play on it. If you think that's a mistake, write to us."
        case .refused: "The sign-in didn't go through. Try again or pick another way."
        case .taken: "It already has a hero. Log in with its password, or sign in the way you did the first time."
        case .noHero: "This account is new. Make a hero, or try the way you signed in before."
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
