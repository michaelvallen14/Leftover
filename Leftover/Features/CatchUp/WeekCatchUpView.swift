import PhotosUI
import SwiftUI
import SwiftData

/// "Catch up on this week": pick screenshots of your bank's transaction
/// list, check what was found since Monday, and add it. For people who
/// start using Leftover mid-week.
struct WeekCatchUpView: View {
    private enum Stage: Equatable {
        case start
        case reading
        case review([WeekCatchUp.Candidate], unread: Int)
        case added(Int)
        case problem(String)
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var stage: Stage = .start
    @State private var picked: [PhotosPickerItem] = []
    @State private var ticked: Set<Int> = []
    @State private var readingText = "Reading your screenshots…"

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.m) {
                switch stage {
                case .start: start
                case .reading: reading
                case .review(let candidates, let unread): review(candidates, unread: unread)
                case .added(let count): added(count)
                case .problem(let message): problem(message)
                }
            }
            .padding(Theme.Spacing.m)
            .animation(Theme.Motion.standard, value: stage)
        }
        .safeAreaInset(edge: .bottom) { bottomButton }
        .appBackground()
        .navigationTitle("Catch up on this week")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: picked) { Task { await read() } }
    }

    // MARK: - Stages

    private var start: some View {
        VStack(spacing: Theme.Spacing.m) {
            LeftyBubble(text: "Started mid-week? Show me your bank's transactions and I'll add what you spent since Monday.")
            VStack(alignment: .leading, spacing: Theme.Spacing.m - 4) {
                hint("1", "Open your bank app's transaction list")
                hint("2", "Screenshot it, scrolling back to Monday")
                hint("3", "Pick the screenshots here")
            }
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CardFill(cornerRadius: Theme.Radius.card))
            tip
            Text("The text on the screenshots (not the images) is sent to Claude to read the list. You check everything before it's added.")
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var reading: some View {
        VStack(spacing: Theme.Spacing.m) {
            ProgressView()
                .controlSize(.large)
                .padding(.top, Theme.Spacing.xl)
            Text(readingText)
                .contentTransition(.numericText())
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func review(_ candidates: [WeekCatchUp.Candidate], unread: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if unread > 0 {
                Label(unread == 1
                      ? "1 screenshot couldn't be read. Try it again on its own."
                      : "\(unread) screenshots couldn't be read. Try them again, a few at a time.",
                      systemImage: "exclamationmark.triangle")
                    .font(Theme.Fonts.secondary)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .padding(Theme.Spacing.m - 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CardFill(cornerRadius: Theme.Radius.row))
            }
            if candidates.isEmpty {
                LeftyBubble(text: "I couldn't find any payments since Monday on those screenshots. Try ones that show the dates.")
            } else {
                Text("FOUND \(candidates.count) SINCE MONDAY")
                    .font(Theme.Fonts.sectionHeader)
                    .tracking(0.8)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .padding(.horizontal, Theme.Spacing.s)
                VStack(spacing: 0) {
                    ForEach(candidates) { candidate in
                        row(candidate)
                        if candidate.id != candidates.last?.id {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
                .background(CardFill(cornerRadius: Theme.Radius.card))
                if candidates.contains(where: \.alreadyLogged) {
                    Text("Unticked ones look like payments you've already logged.")
                        .font(Theme.Fonts.secondary)
                        .foregroundStyle(Theme.Colors.textSecondary)
                        .padding(.horizontal, Theme.Spacing.s)
                }
            }
        }
    }

    private func row(_ candidate: WeekCatchUp.Candidate) -> some View {
        let isOn = ticked.contains(candidate.id)
        return Button {
            if isOn { ticked.remove(candidate.id) } else { ticked.insert(candidate.id) }
        } label: {
            HStack(spacing: Theme.Spacing.m - 4) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isOn ? Theme.Colors.mint : Theme.Colors.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.merchant)
                        .font(Theme.Fonts.rowTitle)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .lineLimit(1)
                    Text(candidate.alreadyLogged
                         ? "\(DayFormatter.title(for: candidate.date)) · already logged?"
                         : DayFormatter.title(for: candidate.date))
                        .font(Theme.Fonts.rowDetail)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                Spacer()
                Text(MoneyFormatter.string(cents: candidate.amountCents))
                    .font(Theme.Fonts.rowAmountStrong)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.vertical, Theme.Spacing.s + 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func added(_ count: Int) -> some View {
        VStack(spacing: Theme.Spacing.m) {
            LeftyBubble(text: count == 1
                        ? "Added 1 payment. Your week is up to date."
                        : "Added \(count) payments. Your week is up to date.")
            Text("Anything without a category is waiting under To review.")
                .font(Theme.Fonts.secondary)
                .foregroundStyle(Theme.Colors.textSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private func problem(_ message: String) -> some View {
        LeftyBubble(text: message)
    }

    /// Readable screenshots are what make this work.
    private var tip: some View {
        Label {
            Text("Make sure every payment's **name and amount** are fully on screen, not cut off at the top or bottom. Up to 10 screenshots.")
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "lightbulb")
                .foregroundStyle(Theme.Colors.mint)
        }
        .font(Theme.Fonts.secondary)
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(Theme.Spacing.m - 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CardFill(cornerRadius: Theme.Radius.row))
    }

    private func hint(_ number: String, _ text: String) -> some View {
        HStack(spacing: Theme.Spacing.m - 4) {
            Text(number)
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.Colors.onMint)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Theme.Colors.mint))
            Text(text)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
    }

    // MARK: - Bottom button

    @ViewBuilder
    private var bottomButton: some View {
        Group {
            switch stage {
            case .start, .problem:
                PhotosPicker(selection: $picked, maxSelectionCount: 10, matching: .screenshots) {
                    buttonLabel("Choose screenshots", systemImage: "photo.on.rectangle")
                }
            case .review(let candidates, _) where !candidates.isEmpty:
                Button { add(candidates) } label: {
                    buttonLabel(ticked.count == 1 ? "Add 1 payment" : "Add \(ticked.count) payments", systemImage: "plus")
                }
                .disabled(ticked.isEmpty)
            case .review:
                PhotosPicker(selection: $picked, maxSelectionCount: 10, matching: .screenshots) {
                    buttonLabel("Choose other screenshots", systemImage: "photo.on.rectangle")
                }
            case .added:
                Button { dismiss() } label: { buttonLabel("Done", systemImage: "checkmark") }
            case .reading:
                EmptyView()
            }
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(Theme.Colors.mint)
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.bottom, Theme.Spacing.s)
    }

    private func buttonLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(Theme.Colors.onMint)
            .frame(maxWidth: .infinity, minHeight: 34)
    }

    // MARK: - Actions

    private func read() async {
        guard !picked.isEmpty else { return }
        guard let key = Secrets.claudeAPIKey else {
            stage = .problem("Reading a transaction list needs a Claude API key, and this copy of Leftover doesn't have one. You can still add payments by hand.")
            picked = []
            return
        }
        stage = .reading
        readingText = "Reading your screenshots…"
        var images: [Data] = []
        for item in picked {
            if let data = try? await item.loadTransferable(type: Data.self) { images.append(data) }
        }
        picked = []
        do {
            let importer = WeekCatchUpImporter(context: context, extractor: ClaudeHistoryClient(apiKey: key))
            let result = try await importer.read(images: images) { done, total in
                readingText = total > 1 ? "Reading \(done) of \(total)…" : "Reading your screenshot…"
            }
            ticked = Set(result.candidates.filter { !$0.alreadyLogged }.map(\.id))
            stage = .review(result.candidates, unread: result.unreadScreenshots)
        } catch {
            stage = .problem("I couldn't read those screenshots. Check your connection, then try again with a few at a time.")
        }
    }

    private func add(_ candidates: [WeekCatchUp.Candidate]) {
        let chosen = candidates.filter { ticked.contains($0.id) }
        do {
            let count = try WeekCatchUpImporter.add(chosen, context: context)
            WidgetSnapshotWriter.refresh(context: context)
            stage = .added(count)
        } catch {
            stage = .problem("Those payments couldn't be saved. Please try again.")
        }
    }
}

/// Lefty with a short line in a glass speech bubble.
struct LeftyBubble: View {
    let text: String
    var mood: AvatarMood = .chill

    var body: some View {
        VStack(spacing: Theme.Spacing.s) {
            Text(text)
                .font(Theme.Fonts.body)
                .foregroundStyle(Theme.Colors.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Theme.Spacing.m)
                .background(CardFill(cornerRadius: Theme.Radius.card))
            AvatarView(mood: mood, size: 90, animated: true)
        }
        .padding(.top, Theme.Spacing.s)
    }
}
