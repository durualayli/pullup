//
//  CreatePostView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import SwiftUI

/// The main view for the creating post page
struct CreatePostView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = CreatePostViewModel()
    @State private var title = ""
    @State private var time = ""
    @State private var selectedGroup: GroupModel? = nil
    @State private var showCamera = false
    @State private var showLibrary = false
    var onPostCreated: () async -> Void
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        imagePicker
                        inputs
                        groupsPicker
                        if let error = viewModel.errorMessage {
                            errorText(error: error)
                        }
                        button
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
        .sheet(isPresented: $showLibrary) {
                ImagePickerView(image: $viewModel.selectedImage, sourceType: .photoLibrary)
        }
        .sheet(isPresented: $showCamera) {
            ImagePickerView(image: $viewModel.selectedImage, sourceType: .camera)
        }
        .task {
            await viewModel.fetchGroups()
        }
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        HStack {
            Text("new plan")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 28))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Constants.Colors.white)
            }
        }
    }
    
    private var button: some View {
        Button {
            Task {
                let success = await viewModel.createPost(title: title, time: time,
                                                         groupId: selectedGroup?.id)
                if success {
                    await onPostCreated()
                    dismiss()
                }
            }
        } label: {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            } else {
                Text("pull up")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .disabled(viewModel.isLoading)
        .customShadow()
    }
    
    private var imagePicker: some View {
        VStack(spacing: 10) {
            if let image = viewModel.selectedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .onTapGesture {
                        showLibrary = true
                    }
            } else {
                HStack(spacing: 12) {
                    Button {
                        showLibrary = true
                    } label: {
                        HStack {
                            Image(systemName: "photo")
                                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                            Text("library")
                                .font(Constants.Fonts.labelNormal)
                                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 80)
                        .customShadow()
                        .glass()
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                    }
                    Button {
                        showCamera = true
                    } label: {
                        HStack {
                            Image(systemName: "camera")
                                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                            Text("camera")
                                .font(Constants.Fonts.labelNormal)
                                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 80)
                        .customShadow()
                        .glass()
                        .contentShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
            }
        }
    }
    
    private var inputs: some View {
        VStack(spacing: 12) {
            inputField(placeholder: "what are you doing? (keep it short)", text: $title)
            inputField(placeholder: "when? (e.g. tonight 8pm)", text: $time)
        }
    }
    
    private var groupsPicker: some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            Text("who can see this?")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.7))
            Button {
                selectedGroup = nil
            } label: {
                HStack {
                    Image(systemName: selectedGroup == nil ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(Constants.Colors.white)
                    Text("all friends")
                        .font(Constants.Fonts.labelNormal)
                        .foregroundStyle(Constants.Colors.white)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(selectedGroup == nil ? Constants.Colors.white.opacity(0.12) :
                                Constants.Colors.white.opacity(0))
                .customShadow()
                .glass()
                .contentShape(Rectangle())
            }
            ForEach(viewModel.groups) { group in
                Button {
                    selectedGroup = group
                } label: {
                    HStack {
                        Image(systemName: selectedGroup?.id == group.id ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(Constants.Colors.white)
                        Text(group.name)
                            .font(Constants.Fonts.labelNormal)
                            .foregroundStyle(Constants.Colors.white)
                            .lineLimit(1)
                        Spacer()
                        Text("\(group.members.count) members")
                            .font(Constants.Fonts.labelLight)
                            .foregroundStyle(Constants.Colors.white.opacity(0.6))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(selectedGroup?.id == group.id ?
                                Constants.Colors.white.opacity(0.12) : Constants.Colors.white.opacity(0))
                    .customShadow()
                    .glass()
                    .contentShape(Rectangle())
                }
            }
        }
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

// MARK: - Previews

#Preview {
    CreatePostView(onPostCreated: {})
}
