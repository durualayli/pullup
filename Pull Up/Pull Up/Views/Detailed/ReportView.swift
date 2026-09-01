//
//  ReportView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/3/26.
//

import SwiftUI

/// The main view for the report sheet
struct ReportView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = ReportViewModel()
    let targetType: String
    let targetId: Int

    // MARK: - UI

    var body: some View {
        NavigationStack {
            ZStack {
                Constants.Colors.coral.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 20) {
                    title
                    reasonPicker
                    detailsField
                    Spacer()
                    submitButton
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 24)
            }
        }
        .presentationBackground(Constants.Colors.coral)
    }
    
    // MARK: - Supporting
    
    private var title: some View {
        HStack {
            Text("report")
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
            .buttonStyle(.plain)
        }
    }
    
    private var reasonPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("reason")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
            Picker("", selection: $viewModel.reason) {
                ForEach(viewModel.reasons, id: \.self) { Text($0) }
            }
            .pickerStyle(.menu)
            .tint(Constants.Colors.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glass()
            .customShadow()
        }
    }
    
    private var detailsField: some View {
        TextField("", text: $viewModel.details, prompt: Text("additional details (optional)")
            .foregroundStyle(Constants.Colors.white.opacity(0.5)))
        .foregroundStyle(Constants.Colors.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .glass()
        .customShadow()
    }
    
    private var submitButton: some View {
        Button {
            Task {
                if await viewModel.submit(targetType: targetType, targetId: targetId) {
                    dismiss()
                }
            }
        } label: {
            if viewModel.isSubmitting {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                Text("submit")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .customShadow()
        .disabled(viewModel.isSubmitting)
    }
}

// MARK: - Previews

#Preview("Report View") {
    ReportView(targetType: "user", targetId: 1)
}
