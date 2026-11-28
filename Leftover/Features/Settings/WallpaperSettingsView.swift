import PhotosUI
import SwiftUI
import WidgetKit

/// Settings › Wallpaper: four built-in wallpapers or your own photo.
struct WallpaperSettingsView: View {
    @AppStorage(WallpaperSettings.Key.wallpaper, store: AppGroup.defaults)
    private var wallpaper: Wallpaper = .default
    @AppStorage(WallpaperSettings.Key.photoVersion, store: AppGroup.defaults)
    private var photoVersion = 0

    @State private var pickedItem: PhotosPickerItem?
    @State private var blur = WallpaperSettings.photoBlur
    @AppStorage(WallpaperSettings.Key.photoDim, store: AppGroup.defaults)
    private var dim = WallpaperSettings.defaultDim
    @State private var isWorking = false
    @State private var failed = false

    private let columns = [GridItem(.flexible(), spacing: Theme.Spacing.m), GridItem(.flexible(), spacing: Theme.Spacing.m)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                LazyVGrid(columns: columns, spacing: Theme.Spacing.m) {
                    ForEach(Wallpaper.allCases.filter { $0 != .photo }) { option in
                        Button { choose(option) } label: { tile(for: option) }
                            .buttonStyle(.plain)
                    }
                    photoTile
                }

                if hasPhoto {
                    photoControls
                        .transition(.opacity)
                }

                Text(failed
                     ? "That photo couldn't be opened. Try another one."
                     : "Your photo stays on this iPhone. At full Dim, every number stays easy to read on it.")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(failed ? Theme.Colors.coral : Theme.Colors.textSecondary)
            }
            .padding(Theme.Spacing.m)
            .animation(Theme.Motion.standard, value: wallpaper)
            .animation(Theme.Motion.standard, value: photoVersion)
        }
        .appBackground()
        .navigationTitle("Wallpaper")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickedItem) { Task { await usePickedPhoto() } }
    }

    private var hasPhoto: Bool {
        _ = photoVersion // re-check after each save
        return WallpaperPhotoStore.hasPhoto
    }

    // MARK: - Tiles

    private func tile(for option: Wallpaper) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            preview(for: option)
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
                .overlay(selectionRing(isSelected: wallpaper == option))
                .overlay(alignment: .bottomTrailing) { checkmark(isSelected: wallpaper == option) }
            Text(option.displayName)
                .font(Theme.Fonts.body.weight(.medium))
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(option.displayName)
        .accessibilityAddTraits(wallpaper == option ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private func preview(for option: Wallpaper) -> some View {
        if option == .mint {
            AppBackground(splash: .home, wallpaperOverride: .mint)
        } else {
            WallpaperFill(wallpaper: option)
        }
    }

    /// Picks a photo the first time; afterwards it selects the saved photo.
    @ViewBuilder
    private var photoTile: some View {
        if hasPhoto {
            Button { choose(.photo) } label: { tile(for: .photo) }
                .buttonStyle(.plain)
        } else {
            PhotosPicker(selection: $pickedItem, matching: .images) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    ZStack {
                        CardFill(cornerRadius: Theme.Radius.card)
                        if isWorking {
                            ProgressView()
                        } else {
                            Image(systemName: "photo.badge.plus")
                                .font(.title)
                                .foregroundStyle(Theme.Colors.mint)
                        }
                    }
                    .frame(height: 150)
                    Text("Your photo")
                        .font(Theme.Fonts.body.weight(.medium))
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose a photo")
        }
    }

    private func selectionRing(isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
            .strokeBorder(isSelected ? Theme.Colors.mint : Theme.Colors.hairline, lineWidth: isSelected ? 3 : Theme.hairlineWidth)
    }

    @ViewBuilder
    private func checkmark(isSelected: Bool) -> some View {
        if isSelected {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Theme.Colors.mint)
                .padding(Theme.Spacing.s)
                .transition(.scale.combined(with: .opacity))
        }
    }

    // MARK: - Photo controls

    private var photoControls: some View {
        VStack(alignment: .leading, spacing: 0) {
            PhotosPicker(selection: $pickedItem, matching: .images) {
                HStack {
                    Label("Choose a different photo", systemImage: "photo")
                    Spacer()
                    if isWorking { ProgressView() }
                }
                .foregroundStyle(Theme.Colors.textPrimary)
                .padding(Theme.Spacing.m)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider().padding(.horizontal, Theme.Spacing.m)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Text("Photo blur")
                    .foregroundStyle(Theme.Colors.textPrimary)
                Slider(value: $blur, in: 0...1) {
                    Text("Photo blur")
                } minimumValueLabel: {
                    Image(systemName: "drop").accessibilityLabel("Less blur")
                } maximumValueLabel: {
                    Image(systemName: "drop.fill").accessibilityLabel("More blur")
                } onEditingChanged: { editing in
                    if !editing { Task { await reblur() } }
                }
                .tint(Theme.Colors.mint)
                .foregroundStyle(Theme.Colors.textSecondary)
                .accessibilityLabel("Photo blur")
            }
            .padding(Theme.Spacing.m)

            Divider().padding(.horizontal, Theme.Spacing.m)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                HStack {
                    Text("Dim")
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Spacer()
                    Text(dim >= 0.99 ? "Always readable" : "Some text may be harder to read")
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .contentTransition(.opacity)
                }
                Slider(value: $dim, in: 0...1) {
                    Text("Dim")
                } minimumValueLabel: {
                    Image(systemName: "sun.max").accessibilityLabel("Less dim")
                } maximumValueLabel: {
                    Image(systemName: "sun.min").accessibilityLabel("More dim, easiest to read")
                }
                .tint(Theme.Colors.mint)
                .foregroundStyle(Theme.Colors.textSecondary)
                .accessibilityLabel("Dim")
                .onChange(of: dim) { WidgetCenter.shared.reloadAllTimelines() }
            }
            .padding(Theme.Spacing.m)
            .animation(Theme.Motion.standard, value: dim >= 0.99)
        }
        .background(CardFill(cornerRadius: Theme.Radius.card))
    }

    // MARK: - Actions

    private func choose(_ option: Wallpaper) {
        wallpaper = option
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func usePickedPhoto() async {
        guard let item = pickedItem else { return }
        isWorking = true
        failed = false
        defer { isWorking = false; pickedItem = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else { throw WallpaperPhotoStore.Failure.unreadable }
            try await Task.detached(priority: .userInitiated) { try WallpaperPhotoStore.save(photoData: data) }.value
            choose(.photo)
        } catch {
            failed = true
        }
    }

    private func reblur() async {
        let amount = blur
        isWorking = true
        defer { isWorking = false }
        try? await Task.detached(priority: .userInitiated) { try WallpaperPhotoStore.render(blur: amount) }.value
    }
}

#Preview {
    NavigationStack { WallpaperSettingsView() }
}
