//
//  ContentView.swift
//  WAFManager
//
//  Created by Blaine Wilson on 11/15/26.
//

import SwiftUI

struct ContentView: View {
    @State private var manager = APIConnectionManager()

    var body: some View {
        AppRootView(manager: manager)
    }
}

#Preview {
    ContentView()
}
