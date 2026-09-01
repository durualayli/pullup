//
//  CreateGroupView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/5/26.
//

import SwiftUI

/// The main view for the creating groups sheet
struct CreateGroupView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: CreateGroupViewModel
    @State private var groupName = ""
    @State private var selectedImage: UIImage?
    @State private var showImagePicker = false
    @State private var isSubmitting = false
    var onCreated: (GroupModel) -> Void
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                header
                imagePicker
                nameInput
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        membersPicker
                        if let error = viewModel.errorMessage {
                            errorText(error: error)
                        }
                        button
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePickerView(image: $selectedImage, sourceType: .photoLibrary)
        }
        .task {
            await viewModel.fetchFriends()
        }
        .onChange(of: selectedImage) { _, _ in
            viewModel.errorMessage = nil
        }
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        HStack {
            Text("new group")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Constants.Colors.white)
            }
            .buttonStyle(.plain)
            .highPriorityGesture(TapGesture().onEnded { dismiss() })
        }
    }

    private var imagePicker: some View {
        Group {
            if let selectedImage {
                Image(uiImage: selectedImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .onTapGesture { showImagePicker = true }
            } else {
                Button { showImagePicker = true } label: {
                    HStack {
                        Image(systemName: "photo")
                            .foregroundStyle(Constants.Colors.white.opacity(0.6))
                        Text("add photo")
                            .font(Constants.Fonts.labelNormal)
                            .foregroundStyle(Constants.Colors.white.opacity(0.6))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                    .glass()
                    .customShadow()
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                }
            }
        }
    }
    
    private var nameInput: some View {
        inputField(placeholder: "group name", text: $groupName)
    }
    
    private var membersPicker: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("add friends")
                .font(Constants.Fonts.h2)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            if viewModel.friends.isEmpty {
                noFriends
            } else {
                ForEach(viewModel.friends) { friend in
                    HStack {
                        ProfileImageView(user: friend, size: 32, tappable: true)
                        VStack(alignment: .leading) {
                            Text(friend.name)
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text("@\(friend.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: viewModel.selectedIds.contains(friend.id) ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(Constants.Colors.white.opacity(0.8))
                            .font(.system(size: 18))
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if viewModel.selectedIds.contains(friend.id) {
                            viewModel.selectedIds.remove(friend.id)
                        } else {
                            viewModel.selectedIds.insert(friend.id)
                        }
                    }
                }
            }
        }
    }
    
    private var noFriends: some View {
            Text("no friends yet")
                .font(Constants.Fonts.h3)
                .foregroundStyle(Constants.Colors.white.opacity(0.4))
    }
    
    private var button: some View {
        Button {
            guard !viewModel.isLoading, !isSubmitting else { return }
            guard selectedImage != nil else {
                viewModel.errorMessage = "please add a group photo"
                return
            }
            isSubmitting = true
            Task {
                var imageUrl: String?
                if let selectedImage,
                   let imageData = selectedImage.jpegData(compressionQuality: 0.6) {
                    imageUrl = try? await NetworkManager.shared.uploadImage(imageData, folder: "groups")
                }
                if let group = await viewModel.createGroup(name: groupName, imageUrl: imageUrl) {
                    onCreated(group)
                    dismiss()
                }
                isSubmitting = false
            }
        } label: {
            if isSubmitting {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            } else {
                Text("create group")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .disabled(viewModel.isLoading || isSubmitting)
        .customShadow()
    }
    
    private func inputField(placeholder: String, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(placeholder)
            .foregroundStyle(Constants.Colors.white.opacity(0.6)))
        .font(Constants.Fonts.labelNormal)
        .foregroundStyle(Constants.Colors.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .customShadow()
        .glass()
    }
    
    private func errorText(error: String) -> some View {
        Text(error)
            .font(Constants.Fonts.labelNormal)
            .foregroundStyle(Constants.Colors.white)
    }
}

// MARK - Previews

#Preview("Create Group") {
    let vm = CreateGroupViewModel()
    let friends: [User] = [
        User.make(id: 1, name: "Jake Liu", username: "jakeliu"),
        User.make(id: 2, name: "Ava Martin", username: "avamartin"),
        User.make(id: 3, name: "Riya Khan", username: "riyakhan"),
    ]
    vm.friends = friends
    return CreateGroupView(viewModel: vm, onCreated: { _ in })
}
