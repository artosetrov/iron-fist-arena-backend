import SwiftUI

// MARK: - City Building Data Model

/// A place in the city. Where it stands on the painting is `CityMap`'s business.
struct CityBuilding: Identifiable {
    let id: String
    /// Its portrait: the locked card, the unlock ceremony, the level-up window.
    let imageName: String
    /// On the hanging sign.
    let label: String
    /// nil = no screen yet: the hub leaves it out.
    let route: AppRoute?
}

// MARK: - The buildings

let defaultCityBuildings: [CityBuilding] = [
    CityBuilding(
        id: "shop",
        imageName: "building-shop",
        label: "Shop",
        route: .shop
    ),
    CityBuilding(
        id: "battlepass",
        imageName: "building-battlepass",
        label: tr("Battle Pass", "Сезон"),
        route: .battlePass
    ),
    CityBuilding(
        id: "achievements",
        imageName: "building-achievements",
        label: tr("Achievements", "Летопись"),
        route: .achievements
    ),
    CityBuilding(
        id: "gold-mine",
        imageName: "building-gold-mine",
        label: "Gold Mine",
        route: .goldMine
    ),
    CityBuilding(
        id: "tavern",
        imageName: "building-tavern",
        label: "Tavern",
        route: .tavern
    ),
    CityBuilding(
        id: "arena",
        imageName: "building-arena",
        label: "Arena",
        route: .arena
    ),
    CityBuilding(
        id: "dungeon",
        imageName: "building-dungeon",
        label: tr("Dungeon Rush", "Спуск"),
        route: .dungeonRush
    ),
    CityBuilding(
        id: "ranks",
        imageName: "building-ranks",
        label: tr("Ranks", "Ранги"),
        route: .leaderboard
    ),
    CityBuilding(
        id: "guild-hall",
        imageName: "building-guild-hall",
        label: tr("Guild Hall", "Зал гильдии"),
        route: .guildHall
    ),
    CityBuilding(
        id: "black-market",
        imageName: "building-black-market",
        label: "Black Market",
        route: .blackMarket
    ),
]

/// The places the hub shows.
var cityBuildings: [CityBuilding] { defaultCityBuildings.filter { $0.route != nil } }
