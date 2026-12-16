import Foundation

public enum ASCIIArtScene: String, CaseIterable, Identifiable, Sendable {
    case sleepingCat
    case steamingTea
    case campfire
    case openBook
    case nightTrain
    case moonStars

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sleepingCat: "Napping Cat"
        case .steamingTea: "Steaming Tea"
        case .campfire: "Night Campfire"
        case .openBook: "Turning Pages"
        case .nightTrain: "Midnight Express"
        case .moonStars: "Stargazing"
        }
    }

    public var frameInterval: TimeInterval {
        switch self {
        case .sleepingCat, .moonStars: 0.55
        case .steamingTea, .openBook: 0.45
        case .campfire, .nightTrain: 0.38
        }
    }

    public static func scene(forVariant variant: Int) -> ASCIIArtScene {
        let count = allCases.count
        let idx = ((variant % count) + count) % count
        return allCases[idx]
    }

    public var frames: [String] {
        switch self {
        case .sleepingCat:
            return [
                [
                    #"               z         "#,
                    #"              z          "#,
                    #"     |\__/,|             "#,
                    #"   _.|o o  |_    ) )     "#,
                    #" -(((---(((---------     "#,
                    #"    \___  _____/         "#,
                    #"        ^^               "#
                ].joined(separator: "\n"),
                [
                    #"                zZ       "#,
                    #"               z         "#,
                    #"     |\__/,|             "#,
                    #"   _.|- -  |_   ( (      "#,
                    #" -(((---(((---------     "#,
                    #"    \___  _____/         "#,
                    #"        ^^               "#
                ].joined(separator: "\n"),
                [
                    #"                 zZz     "#,
                    #"                zZ       "#,
                    #"     |\__/,|             "#,
                    #"   _.|- -  |_    ) )     "#,
                    #" -(((---(((---------     "#,
                    #"    \___  _____/         "#,
                    #"        ^^               "#
                ].joined(separator: "\n"),
                [
                    #"                  Zz     "#,
                    #"                 z       "#,
                    #"     |\__/,|             "#,
                    #"   _.|^ ^  |_   ( (      "#,
                    #" -(((---(((---------     "#,
                    #"    \___  _____/         "#,
                    #"        ^^               "#
                ].joined(separator: "\n")
            ]

        case .steamingTea:
            return [
                [
                    #"       (   )  (          "#,
                    #"        ) (    )         "#,
                    #"       (   )  (          "#,
                    #"      _________          "#,
                    #"     |         |-.       "#,
                    #"     |  TEA    |  |      "#,
                    #"     |         |-'       "#,
                    #"      \_______/          "#,
                    #"    ~~~~~~~~~~~~~        "#
                ].joined(separator: "\n"),
                [
                    #"        ) (    )         "#,
                    #"       (   )  (          "#,
                    #"        ) (    )         "#,
                    #"      _________          "#,
                    #"     |         |-.       "#,
                    #"     |  TEA    |  |      "#,
                    #"     |         |-'       "#,
                    #"      \_______/          "#,
                    #"   ~~~~~~~~~~~~~~~       "#
                ].joined(separator: "\n"),
                [
                    #"       (   )    )        "#,
                    #"        ) (    (         "#,
                    #"       (   )    )        "#,
                    #"      _________          "#,
                    #"     |         |-.       "#,
                    #"     |  TEA    |  |      "#,
                    #"     |         |-'       "#,
                    #"      \_______/          "#,
                    #"    ~ ~ ~ ~ ~ ~ ~        "#
                ].joined(separator: "\n"),
                [
                    #"        ) (   (          "#,
                    #"       (   )   )         "#,
                    #"        ) (   (          "#,
                    #"      _________          "#,
                    #"     |         |-.       "#,
                    #"     |  TEA    |  |      "#,
                    #"     |         |-'       "#,
                    #"      \_______/          "#,
                    #"   ~ ~ ~ ~ ~ ~ ~ ~       "#
                ].joined(separator: "\n")
            ]

        case .campfire:
            return [
                [
                    #"          .   *          "#,
                    #"         (  .  )         "#,
                    #"        ( )   ( )        "#,
                    #"       (  /\ /\  )       "#,
                    #"        )/  Y  \(        "#,
                    #"        /=======\        "#,
                    #"      _/=========\_      "#,
                    #"     (____/   \____)     "#
                ].joined(separator: "\n"),
                [
                    #"        *   .            "#,
                    #"        (   * )          "#,
                    #"       ( )  (  )         "#,
                    #"      (  /\   /\ )       "#,
                    #"        )\  Y  /(        "#,
                    #"        /=======\        "#,
                    #"      _/=========\_      "#,
                    #"     (____/   \____)     "#
                ].joined(separator: "\n"),
                [
                    #"            *   .        "#,
                    #"         ( *   )         "#,
                    #"        (  ) (  )        "#,
                    #"       ( /\  /\  )       "#,
                    #"        )/  Y  \(        "#,
                    #"        /=======\        "#,
                    #"      _/=========\_      "#,
                    #"     (____/   \____)     "#
                ].joined(separator: "\n"),
                [
                    #"         .     *         "#,
                    #"        (  *   )         "#,
                    #"       (  )   ( )        "#,
                    #"      (  /\ /\   )       "#,
                    #"        )\  Y  /(        "#,
                    #"        /=======\        "#,
                    #"      _/=========\_      "#,
                    #"     (____/   \____)     "#
                ].joined(separator: "\n")
            ]

        case .openBook:
            return [
                [
                    #"     *        .          "#,
                    #"    _______   _______    "#,
                    #"   /  ___  \ /  ___  \   "#,
                    #"  |  /___\  |  /___\  |  "#,
                    #"  |  _____  |  _____  |  "#,
                    #"  |         |         |  "#,
                    #"  |_________|_________|  "#,
                    #"   \_______/ \_______/   "#
                ].joined(separator: "\n"),
                [
                    #"     .    /   *          "#,
                    #"    _____/    _______    "#,
                    #"   /  __/|   /  ___  \   "#,
                    #"  |  /__||  |  /___\  |  "#,
                    #"  |  ___||  |  _____  |  "#,
                    #"  |     ||  |         |  "#,
                    #"  |_____||__|_________|  "#,
                    #"   \_______/ \_______/   "#
                ].joined(separator: "\n"),
                [
                    #"          \     .        "#,
                    #"    _______\  _______    "#,
                    #"   /  ___  |\|  ___  \   "#,
                    #"  |  /___\ ||  /___\  |  "#,
                    #"  |  _____ ||  _____  |  "#,
                    #"  |        ||         |  "#,
                    #"  |________||_________|  "#,
                    #"   \_______/ \_______/   "#
                ].joined(separator: "\n"),
                [
                    #"     .        *          "#,
                    #"    _______   _______    "#,
                    #"   /  ___  \ /  ___  \   "#,
                    #"  |  /___\  |  /___\  |  "#,
                    #"  |  _____  |  _____  |  "#,
                    #"  |  _____  |  _____  |  "#,
                    #"  |_________|_________|  "#,
                    #"   \_______/ \_______/   "#
                ].joined(separator: "\n")
            ]

        case .nightTrain:
            return [
                [
                    #"    o O .      *    .    "#,
                    #"   o     ____  _   _     "#,
                    #"  _][_n_i_|__|[_]|[_]    "#,
                    #" (________|__|___|___|   "#,
                    #"   O--O    O-O  O-O      "#,
                    #" ======================== "#
                ].joined(separator: "\n"),
                [
                    #"     o O .   .    *      "#,
                    #"    o    ____  _   _     "#,
                    #"  _][_n_i_|__|[_]|[_]    "#,
                    #" (________|__|___|___|   "#,
                    #"   o--o    o-o  o-o      "#,
                    #" -=--=--=--=--=--=--=--=- "#
                ].joined(separator: "\n"),
                [
                    #"      o O .    *    .    "#,
                    #"     o   ____  _   _     "#,
                    #"  _][_n_i_|__|[_]|[_]    "#,
                    #" (________|__|___|___|   "#,
                    #"   O--O    O-O  O-O      "#,
                    #" ==--==--==--==--==--==-- "#
                ].joined(separator: "\n"),
                [
                    #"       o O     .   *     "#,
                    #"    .    ____  _   _     "#,
                    #"  _][_n_i_|__|[_]|[_]    "#,
                    #" (________|__|___|___|   "#,
                    #"   o--o    o-o  o-o      "#,
                    #" --=--=--=--=--=--=--=--= "#
                ].joined(separator: "\n")
            ]

        case .moonStars:
            return [
                [
                    #"       *      _.._   .   "#,
                    #"    .       .' .-'`      "#,
                    #"           /  /      *   "#,
                    #"     +     |  |          "#,
                    #"           \  \   .      "#,
                    #"    .       '._'-._      "#,
                    #"        *      ```   +   "#,
                    #"   ~(   )~~      ~(  )~  "#
                ].joined(separator: "\n"),
                [
                    #"       +      _.._   *   "#,
                    #"    *       .' .-'`      "#,
                    #"           /  /      .   "#,
                    #"     .     |  |          "#,
                    #"           \  \   *      "#,
                    #"    +       '._'-._      "#,
                    #"        .      ```   *   "#,
                    #"    ~(   )~~    ~(  )~   "#
                ].joined(separator: "\n"),
                [
                    #"       .      _.._   +   "#,
                    #"    +       .' .-'`      "#,
                    #"           /  /      +   "#,
                    #"     *     |  |          "#,
                    #"           \  \   +      "#,
                    #"    *       '._'-._      "#,
                    #"        +      ```   .   "#,
                    #"     ~(   )~~  ~(  )~    "#
                ].joined(separator: "\n"),
                [
                    #"       *      _.._   .   "#,
                    #"    .       .' .-'`      "#,
                    #"           /  /      *   "#,
                    #"     +     |  |          "#,
                    #"           \  \   .      "#,
                    #"    .       '._'-._      "#,
                    #"        +      ```   +   "#,
                    #"    ~(   )~~    ~(  )~   "#
                ].joined(separator: "\n")
            ]
        }
    }
}
