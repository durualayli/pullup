//
//  EditGroupView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/9/26.
//

import SwiftUI
import Kingfisher

/// The main view for the editing groups sheet
struct EditGroupView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var viewModel: FriendsViewModel
    @State private var groupName: String
    @State private var selectedImage: UIImage?
    @State private var showImagePicker = false
    @State private var isLoading = false
    @State private var showDeleteAlert = false
    @State private var currentMemberIds: Set<Int> = []
    let group: GroupModel

    init(group: GroupModel, viewModel: FriendsViewModel) {
        self.group = group
        self.viewModel = viewModel
        _groupName = State(initialValue: group.name)
        _currentMemberIds = State(initialValue: Set(group.members.map { $0.user.id }))
    }

    private var members: [User] {
        allUsers.filter { currentMemberIds.contains($0.id) }
    }

    private var nonMembers: [User] {
        allUsers.filter { !currentMemberIds.contains($0.id) }
    }

    private var allUsers: [User] {
        var users = group.members.map { $0.user }
        for friend in viewModel.friends {
            if !users.contains(where: { $0.id == friend.id }) {
                users.append(friend)
            }
        }
        return users
    }
    
    // MARK: UI

    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                headerSection
                imageSection
                nameSection
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        membersSection
                        nonMembersSection
                        saveButton
                        deleteButton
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
        .alert("delete group?", isPresented: $showDeleteAlert) {
            Button("delete", role: .destructive) {
                Task {
                    await viewModel.deleteGroup(groupId: group.id)
                    dismiss()
                }
            }
            Button("cancel", role: .cancel) {}
        } message: {
            Text("this can't be undone")
        }
    }
    
    // MARK: - Supporting

    private var headerSection: some View {
        HStack {
            Text("edit group")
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

    private var imageSection: some View {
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
            } else if let imageUrl = group.imageUrl, let url = URL(string: imageUrl) {
                KFImage(url)
                    .placeholder {
                        Rectangle().fill(Constants.Colors.white.opacity(0.15))
                    }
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

    private var nameSection: some View {
        TextField("", text: $groupName, prompt: Text("group name")
            .foregroundStyle(Constants.Colors.white.opacity(0.6)))
        .font(Constants.Fonts.labelNormal)
        .foregroundStyle(Constants.Colors.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .customShadow()
        .glass()
    }

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !members.isEmpty {
                Text("members")
                    .font(Constants.Fonts.h2)
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                ForEach(members) { user in
                    HStack {
                        ProfileImageView(user: user, size: 32, tappable: true)
                        VStack(alignment: .leading) {
                            Text(user.name)
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text("@\(user.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        if user.id != NetworkManager.shared.currentUser?.id {
                            Button {
                                withAnimation(.spring()) {
                                    _ = currentMemberIds.remove(user.id)
                                }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(Constants.Colors.white.opacity(0.6))
                                    .font(.system(size: 18))
                            }
                        }
                    }
                    .transition(.move(edge: .leading).combined(with: .opacity))
                }
            }
        }
    }

    private var nonMembersSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !nonMembers.isEmpty {
                Text("add friends")
                    .font(Constants.Fonts.h2)
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                ForEach(nonMembers) { user in
                    HStack {
                        ProfileImageView(user: user, size: 32, tappable: true)
                        VStack(alignment: .leading) {
                            Text(user.name)
                                .font(Constants.Fonts.bodyBold)
                                .foregroundStyle(Constants.Colors.white)
                                .lineLimit(1)
                            Text("@\(user.username ?? "")")
                                .font(Constants.Fonts.labelLight)
                                .foregroundStyle(Constants.Colors.grayPale)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            withAnimation(.spring()) {
                                _ = currentMemberIds.insert(user.id)
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(Constants.Colors.white)
                                .font(.system(size: 18))
                        }
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
        }
    }

    private var saveButton: some View {
        Button {
            guard !isLoading else { return }
            Task {
                isLoading = true
                await viewModel.saveGroup(
                    group,
                    name: groupName,
                    selectedImage: selectedImage,
                    currentMemberIds: currentMemberIds
                )
                isLoading = false
                dismiss()
            }
        } label: {
            if isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            } else {
                Text("save changes")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .disabled(isLoading)
        .customShadow()
    }

    private var deleteButton: some View {
        Button { showDeleteAlert = true } label: {
            Text("delete group")
                .font(Constants.Fonts.labelBold)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Constants.Colors.white.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .contentShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

// MARK: - Previews

#Preview("Edit Group") {
    let jake = User.make(id: 1, name: "Jake Liu", username: "jakeliu")
    let ava = User.make(id: 2, name: "Ava Martin", username: "avamartin")
    let riya = User.make(id: 3, name: "Riya Khan", username: "riyakhan")
    let vm = FriendsViewModel()
    vm.friends = [jake, ava, riya]
    let group = GroupModel.make(id: 1, name: "Beach crew", creator: jake, members: [jake, ava])
    return EditGroupView(group: group, viewModel: vm)
}
