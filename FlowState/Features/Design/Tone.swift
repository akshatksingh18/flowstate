import Foundation

/// The colour role a screen model asks for; the view turns it into a colour, so models stay pure.
enum Tone: Equatable {
    case band(Recovery.Band)
    case recovery, strain, sleep, food, heart, body, trends, water, muted
}
