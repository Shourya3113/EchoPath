import SwiftUI

struct ContentView: View {
    
    @State private var started = false
    @State private var statusText: String = "Analyzing..."
    
    var body: some View {
        ZStack {
            
            if started {
                
                ZStack(alignment: .top) {
                    
                    ARExperienceView(statusText: $statusText)
                        .edgesIgnoringSafeArea(.all)
                    
                    Text(statusText)
                        .font(.subheadline)
                        .padding(10)
                        .background(.ultraThinMaterial)
                        .cornerRadius(10)
                        .padding(.top, 60)
                }
                
            } else {
                
                IntroView {
                    started = true
                }
            }
        }
    }
}
