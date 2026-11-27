import SwiftUI

struct IntroView: View {
    
    var onStart: () -> Void
    
    var body: some View {
        VStack(spacing: 30) {
            
            Spacer()
            
            Text("EchoPath")
                .font(.system(size: 42, weight: .bold))
            
            Text("Spatial Awareness Assistant\nPowered by LiDAR + Spatial Audio")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            
            Spacer()
            
            Button(action: {
                onStart()
            }) {
                Text("Start Experience")
                    .font(.headline)
                    .padding()
                    .frame(maxWidth: 250)
                    .background(Color.black)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            
            Spacer()
        }
        .padding()
    }
}
