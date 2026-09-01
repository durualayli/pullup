//
//  Constants.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/2/26.
//

import SwiftUI

/// Constants used in PullUp's design system such as colors, fonts, etc.
struct Constants {
    /// Colors used in PullUp's design system.
    enum Colors {
        //static let coral = Color(red: 246/255, green: 106/255, blue: 95/255)
        static let coral = Color(UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return UIColor(red: 0.05, green: 0.05, blue: 0.05, alpha: 1)
            } else {
                return UIColor(red: 246/255, green: 106/255, blue: 95/255, alpha: 1) 
            }
        })
        static let titleColor = Color(UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return UIColor(red: 246/255, green: 106/255, blue: 95/255, alpha: 0.8)
            } else {
                return UIColor(red: 255/255, green: 255/255, blue: 255/255, alpha: 1)
            }
        })
        static let coralLight = Color(red: 249/255, green: 160/255, blue: 154/255)
        static let coralPale = Color(red: 253/255, green: 219/255, blue: 216/255)
        static let gold1 = Color(red: 232/255, green: 203/255, blue: 124/255)
        static let gold2 = Color(red: 244/255, green: 227/255, blue: 170/255)
        static let gold3 = Color(red: 198/255, green: 166/255, blue: 88/255)
        static let white = Color.white
        static let gray = Color(red: 125/255, green: 132/255, blue: 145/255)
        static let grayLight = Color(red: 176/255, green: 182/255, blue: 192/255)
        static let grayPale = Color(red: 232/255, green: 234/255, blue: 237/255)
        static let black = Color(red: 26/255, green: 26/255, blue: 26/255)
    }
    /// Fonts used in PullUp's design system.
    enum Fonts {
        // H Headers
        static let h0 = Font.custom("Montserrat-Bold", size: 36)
        static let h1 = Font.custom("Montserrat-Bold", size: 24)
        static let h2 = Font.custom("Montserrat-Bold", size: 16)
        static let h3 = Font.custom("Montserrat-Bold", size: 14)
        static let h4 = Font.custom("Montserrat-Bold", size: 12)
        
        // F Headers
        static let f1 = Font.custom("Montserrat-Medium", size: 24)
        static let f2 = Font.custom("Montserrat-Medium", size: 16)
        static let f2Light = Font.custom("Montserrat-Light", size: 16)
        static let f2Regular = Font.custom("Montserrat-Regular", size: 16)
        static let f3 = Font.custom("Montserrat-Medium", size: 14)
        static let f4 = Font.custom("Montserrat-Medium", size: 12)
        
        // S Headers
        static let s0 = Font.custom("BricolageGrotesque-ExtraBold", size: 32)
        static let s1 = Font.custom("BricolageGrotesque-ExtraBold", size: 26)
        static let s2 = Font.custom("BricolageGrotesque-ExtraBold", size: 22)
        static let s3 = Font.custom("BricolageGrotesque-ExtraBold", size: 18)
        static let s4 = Font.custom("BricolageGrotesque-ExtraBold", size: 14)
        static let s5 = Font.custom("Montserrat-Bold", size: 36)
        static let s6 = Font.custom("Montserrat-Bold", size: 24)
        
        // Body
        static let bodyLight = Font.custom("Montserrat-Light", size: 14)
        static let bodyNormal = Font.custom("Montserrat-Regular", size: 14)
        static let bodyMedium = Font.custom("Montserrat-Medium", size: 14)
        static let bodySemibold = Font.custom("Montserrat-SemiBold", size: 14)
        static let bodyBold = Font.custom("Montserrat-Bold", size: 14)
        
        // Labels
        static let labelLight = Font.custom("Montserrat-Light", size: 12)
        static let labelNormal = Font.custom("Montserrat-Regular", size: 12)
        static let labelMedium = Font.custom("Montserrat-Medium", size: 12)
        static let labelSemibold = Font.custom("Montserrat-SemiBold", size: 12)
        static let labelBold = Font.custom("Montserrat-Bold", size: 12)
    }
}
    
    /// Shadow components used in PullUp.
    extension View {
        func customShadow() -> some View {
            self
                .shadow(color: .white.opacity(0.3), radius: 1, y: -1)
                .shadow(color: .black.opacity(0.3), radius: 5, y: 10)
        }
        
        func glass() -> some View {
            self
                .background(Color.white.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.1), Color.white.opacity(0.5)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
        }
    }

