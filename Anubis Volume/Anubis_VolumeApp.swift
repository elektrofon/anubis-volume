//
//  Anubis_VolumeApp.swift
//  Anubis Volume
//
//  Created by Rune Warhuus on 28/12/2025.
//

import SwiftUI

@main
struct Anubis_VolumeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
