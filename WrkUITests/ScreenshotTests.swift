import XCTest

/// Launches the app with demo data and saves screenshots of every screen and posture.
/// CI exports the attachments from the .xcresult bundle.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData"] + args
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String, wait: TimeInterval = 1.5) {
        Thread.sleep(forTimeInterval: wait)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testScreens() {
        var app = launch([])
        shot(app, "01-today")
        app.terminate()

        for tab in ["progress", "protein", "settings"] {
            app = launch(["-tab", tab])
            shot(app, "02-\(tab)")
            app.terminate()
        }
    }

    func testWorkoutPostures() {
        for posture in ["auto", "single", "side", "stacked"] {
            let app = launch(["-openWorkout", "Upper 1"] + (posture == "auto" ? [] : ["-posture", posture]))
            shot(app, "03-workout-\(posture)", wait: 2.5)
            app.terminate()
        }
        let app = launch(["-openWorkout", "Upper 2"])
        shot(app, "04-workout-bodyweight", wait: 2.5)
        app.terminate()
    }

    func testLightAndAccent() {
        var app = launch(["-appearance", "light", "-accent", "blue"])
        shot(app, "07-today-light-blue")
        app.terminate()
        app = launch(["-appearance", "light", "-accent", "orange", "-openWorkout", "Upper 1"])
        shot(app, "07-workout-light-orange", wait: 2.5)
        app.terminate()
        app = launch(["-accent", "purple", "-openWorkout", "Lower", "-posture", "side"])
        shot(app, "07-workout-side-purple", wait: 2.5)
        app.terminate()
        app = launch(["-appearance", "light", "-tab", "settings"])
        shot(app, "07-settings-light")
        app.terminate()
    }

    func testSummary() {
        let app = launch(["-openWorkout", "Lower", "-summary"])
        shot(app, "05-summary", wait: 3)
        app.terminate()
    }

    func testProgressPostures() {
        for posture in ["side", "stacked"] {
            let app = launch(["-tab", "progress", "-posture", posture])
            shot(app, "06-progress-\(posture)")
            app.terminate()
        }
    }
}
