import Desk
import SwiftUI

/// Voyages with partners far away, at home.
struct FarSection: View {
    let online: Online
    @State private var isChoosing = false
    @State private var leaving: Correspondence.Row?

    private var post: Correspondence { online.post }

    var body: some View {
        HomeSection(title: "Sail with someone far away") {
            if post.isOpen {
                ForEach(Array(post.rows.enumerated()), id: \.element.id) { index, row in voyage(row, index) }
                Button {
                    isChoosing = true
                } label: {
                    HomeRow(
                        title: "Begin a Voyage by Post", detail: "You write first, as the Collector. Take as long as you like.",
                        symbol: "envelope")
                }
                .buttonStyle(StillButtonStyle())
                .accessibilityIdentifier("begin-far")
                if post.isInTrouble {
                    Button {
                        Task { await post.refresh() }
                    } label: {
                        HomeRow(
                            title: "Try Again", detail: "Game Center didn’t answer. Nothing you did is lost.",
                            symbol: "arrow.clockwise")
                    }
                    .buttonStyle(StillButtonStyle())
                }
            } else if online.canSignIn {
                Button {
                    online.signIn()
                } label: {
                    HomeRow(
                        title: "Sign In to Game Center", detail: "It carries your letters to a partner anywhere.",
                        symbol: "person.crop.circle")
                }
                .buttonStyle(StillButtonStyle())
            } else {
                Text(
                    online.isRestricted
                        ? "Online play is turned off for this player."
                        : "Game Center carries the letters. To use it, sign in to Game Center in Settings."
                )
                .font(.subheadline)
                .foregroundStyle(Palette.quiet)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $isChoosing) { PartnerView(post: post) }
        .confirmationDialog(
            leaving?.canOpen == true ? "Give up this voyage?" : "Put this voyage away?",
            isPresented: Binding {
                leaving != nil
            } set: {
                if !$0 { leaving = nil }
            },
            titleVisibility: .visible, presenting: leaving
        ) { row in
            Button(row.canOpen ? "Give Up This Voyage" : "Put It Away", role: .destructive) {
                Task { await post.leave(row.id) }
            }
            Button("Keep It", role: .cancel) {}
        } message: { row in
            Text(row.canOpen ? "It ends for your partner too." : "It won’t be in your journal.")
        }
    }

    private func voyage(_ row: Correspondence.Row, _ index: Int) -> some View {
        HStack(spacing: 8) {
            Button {
                post.open(row.id)
            } label: {
                HomeRow(
                    title: row.partner.map { "With \($0)" } ?? "With Someone New", detail: Phrases.state(row),
                    symbol: row.state == .yours ? "envelope.badge" : "hourglass")
            }
            .buttonStyle(StillButtonStyle())
            .disabled(!row.canOpen)
            .accessibilityIdentifier("far-\(index)")
            Button {
                leaving = row
            } label: {
                Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(.rect)
            }
            .buttonStyle(StillButtonStyle())
            .accessibilityLabel(row.canOpen ? "Give up this voyage" : "Put this voyage away")
            .accessibilityIdentifier("give-up-\(index)")
        }
    }
}

/// Chooses who to begin a far voyage with.
struct PartnerView: View {
    let post: Correspondence
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    invite(nil)
                    if !post.friends.isEmpty {
                        HomeSection(title: "Your Game Center friends") { ForEach(post.friends) { invite($0) } }
                    }
                    if post.isInTrouble {
                        Text("Game Center didn’t answer. Try again in a moment.").font(.subheadline)
                    }
                }
                .padding(20)
                .disabled(post.isBeginning)
            }
            .overlay { if post.isBeginning { ProgressView() } }
            .background(Palette.ground)
            .navigationTitle("Choose a Partner")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .foregroundStyle(Palette.ink)
        .tint(Palette.ink)
        .task { await post.loadFriends() }
        #if os(macOS)
            .frame(width: 480, height: 480)
        #endif
    }

    private func invite(_ friend: Friend?) -> some View {
        Button {
            Task {
                // The voyage opens behind this sheet, so the sheet goes only when there is one.
                if await post.begin(with: friend) { dismiss() }
            }
        } label: {
            HomeRow(
                title: friend?.name ?? "Anyone",
                detail: friend == nil
                    ? "Someone who is looking for a partner too." : "Game Center tells them when you have written.",
                symbol: friend == nil ? "globe" : "person")
        }
        .buttonStyle(StillButtonStyle())
        .accessibilityIdentifier(friend.map { "invite-\($0.id)" } ?? "invite-anyone")
    }
}
