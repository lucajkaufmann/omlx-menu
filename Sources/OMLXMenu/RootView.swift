import SwiftUI

struct RootView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Group {
            switch model.page {
            case .home:
                HomeView(model: model)
            case .processor:
                DetailPage(model: model) { ProcessorDetails(model: model) }
            case .memory:
                DetailPage(model: model) { MemoryDetails(model: model) }
            case .network:
                DetailPage(model: model) { NetworkDetails(model: model) }
            }
        }
        .font(.system(size: 13))
        .padding([.horizontal, .top], 16)
        // Detail pages scroll up to the edge of the window instead of being cut off above it.
        .padding(.bottom, model.page == .home ? 16 : 0)
        .frame(width: GlassWindow.size.width, height: GlassWindow.size.height, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: GlassWindow.cornerRadius, style: .continuous))
        .focusEffectDisabled()
    }
}

/// Frame around a page: back button, title and scrolling content.
struct DetailPage<Content: View>: View {
    @ObservedObject var model: AppModel
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Text(model.page.title).font(.system(size: 15, weight: .semibold))
                HStack {
                    Button { model.page = .home } label: {
                        Image(systemName: "chevron.left").fontWeight(.semibold)
                    }
                    .buttonStyle(SoftButtonStyle())
                    .accessibilityLabel("Back")
                    Spacer()
                }
            }
            ScrollView {
                VStack(spacing: 10) { content }.padding(.bottom, 16)
            }
            .scrollIndicators(.never)
        }
    }
}
