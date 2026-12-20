import SwiftUI

/// Stand-in for `@State`. The macOS 27 SDK implements `@State` as a macro whose compiler plugin ships only with full Xcode,
/// so with Command Line Tools alone we use `@StateObject private var x = Var(...)` and `$x.value`. Replace with `@State` once Xcode is installed (optional).
final class Var<T>: ObservableObject {
    @Published var value: T
    init(_ v: T) { value = v }
}
