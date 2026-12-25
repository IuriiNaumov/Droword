import SwiftUI

extension View {
    func solidTopEdge(_ color: Color) -> some View {
        toolbarBackground(color, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}
