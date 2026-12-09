import AppKit
import SwiftUI

struct ProfileEditor: View {
    @State private var draft: Profile
    let isNew: Bool
    let onSave: (Profile) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    private enum Field { case name, emoji }

    init(profile: Profile, isNew: Bool, onSave: @escaping (Profile) -> Void) {
        _draft = State(initialValue: profile)
        self.isNew = isNew
        self.onSave = onSave
    }

    private var trimmedName: String {
        draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Only the first character of the field counts, so a pasted string still makes one avatar.
    private var avatarEmoji: String {
        draft.emoji.first.map(String.init) ?? "🙂"
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 16) {
                ProfileAvatar(emoji: avatarEmoji, color: draft.color, size: 72)
                ColorSwatches(selection: $draft.color)
            }
            .padding(.top, 28)
            .padding(.bottom, 8)

            Form {
                Section {
                    TextField("Name", text: $draft.name, prompt: Text("Personal"))
                        .focused($focusedField, equals: .name)
                    LabeledContent("Emoji") {
                        HStack(spacing: 6) {
                            TextField("Emoji", text: $draft.emoji)
                                .labelsHidden()
                                .multilineTextAlignment(.trailing)
                                .focused($focusedField, equals: .emoji)
                            Button {
                                focusedField = .emoji
                                DispatchQueue.main.async { NSApp.orderFrontCharacterPalette(nil) }
                            } label: {
                                Image(systemName: "face.smiling")
                            }
                            .buttonStyle(.borderless)
                            .help("Choose an emoji")
                        }
                    }
                }

                Section {
                    if draft.isSystem {
                        LabeledContent("Data", value: "Claude's regular data")
                    } else {
                        Toggle(isOn: $draft.separateCodeConfig) {
                            Text("Separate Claude Code config")
                            Text("Gives this profile's Code tab its own memory, skills and settings instead of ~/.claude. Experimental; applies the next time the profile starts.")
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .scrollContentBackground(.hidden)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? "Create Profile" : "Save") {
                    draft.name = trimmedName
                    draft.emoji = avatarEmoji
                    onSave(draft)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(trimmedName.isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { if isNew { focusedField = .name } }
    }
}

private struct ColorSwatches: View {
    @Binding var selection: ProfileColor

    var body: some View {
        HStack(spacing: 10) {
            ForEach(ProfileColor.allCases) { color in
                Button {
                    selection = color
                } label: {
                    Circle()
                        .fill(color.color.gradient)
                        .frame(width: 20, height: 20)
                        .padding(3)
                        .overlay {
                            Circle()
                                .strokeBorder(color.color, lineWidth: 2)
                                .opacity(selection == color ? 1 : 0)
                        }
                }
                .buttonStyle(.plain)
                .help(color.name)
                .accessibilityLabel(color.name)
                .accessibilityAddTraits(selection == color ? .isSelected : [])
            }
        }
    }
}
