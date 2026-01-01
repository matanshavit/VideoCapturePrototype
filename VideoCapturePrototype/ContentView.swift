//
//  ContentView.swift
//  VideoCapturePrototype
//
//  Created by Matan Shavit on 1/1/26.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var camera = CameraManager()

    var body: some View {
        Group {
            if let error = camera.error {
                errorView(message: error)
            } else if camera.isAuthorized {
                cameraView
            } else {
                ProgressView("Requesting camera access...")
            }
        }
        .frame(minWidth: 640, minHeight: 480)
        .onDisappear {
            camera.stop()
        }
    }

    @ViewBuilder
    private var cameraView: some View {
        if let frame = camera.currentFrame {
            Image(decorative: frame, scale: 1.0)
                .resizable()
                .scaledToFit()
        } else {
            ProgressView("Starting camera...")
        }
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text(message)
                .foregroundColor(.red)
        }
    }
}

#Preview {
    ContentView()
}
