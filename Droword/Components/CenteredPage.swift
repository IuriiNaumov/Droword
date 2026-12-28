import SwiftUI

struct CenteredPage<Header: View, Content: View>: View {
    var centered: Bool = true
    var spacing: CGFloat = 18
    @ViewBuilder var header: Header
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            if centered {
                header
                    .padding(.horizontal, DesignSpacing.screenInset)
                    .padding(.top, 8)
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
            GeometryReader { geo in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: spacing) {
                        if !centered { header }
                        content
                    }
                    .padding(.horizontal, DesignSpacing.screenInset)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 560, alignment: .leading)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: centered ? geo.size.height : 0,
                        alignment: centered ? .center : .top
                    )
                }
            }
        }
    }
}

#Preview {
    CenteredPage {
        Text(verbatim: "Level check")
            .font(.largeTitle.bold())
    } content: {
        Text(verbatim: "Centered content")
            .frame(maxWidth: .infinity)
    }
    .safeAreaInset(edge: .bottom) {
        Text(verbatim: "Continue")
            .frame(maxWidth: .infinity)
            .padding()
    }
}
