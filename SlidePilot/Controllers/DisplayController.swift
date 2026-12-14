//
//  DisplayController.swift
//  SlidePilot
//
//  Created by Pascal Braband on 25.04.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Foundation

class DisplayController {
    
    enum NotesPosition: Int, Codable {
        case none, right, left, bottom, top
        
        private func displayMode(for section: PDFPageView.DisplayMode.Section) -> PDFPageView.DisplayMode {
            let edge: CGRectEdge
            switch self {
            case .none: return .full
            case .right: edge = .maxXEdge
            case .left: edge = .minXEdge
            case .bottom: edge = .minYEdge
            case .top: edge = .maxYEdge
            }
            return .split(notesEdge: edge, fraction: DisplayController.notesFraction, section: section)
        }

        func displayModeForNotes() -> PDFPageView.DisplayMode {
            displayMode(for: .notes)
        }

        func displayModeForPresentation() -> PDFPageView.DisplayMode {
            displayMode(for: .presentation)
        }
    }
    
    
    enum CurtainDisplayMode {
        case black, white, none
    }
    
    
    enum NotesMode: Int, Codable {
        case text, split
    }
    
    
    enum PointerAppearance: Int, Codable {
        case cursor, hand, target, targetColor, circle, dot, individual
    }
    
    
    
    
    // MARK: - Variables (Getters)
    public private(set) static var notesPosition: NotesPosition = .none
    static let defaultNotesFraction: CGFloat = 0.5
    private(set) static var notesFraction = defaultNotesFraction
    public private(set) static var notesMode: NotesMode = .text
    
    public private(set) static var isBlackCurtainDisplayed: Bool = false
    public private(set) static var isWhiteCurtainDisplayed: Bool = false
    public private(set) static var isNavigatorDisplayed: Bool = false
    public private(set) static var isPointerDisplayed: Bool = false
    public private(set) static var areDrawingToolsDisplayed: Bool = false
    
    public static var layoutConfiguration: LayoutConfiguration {
        if let layoutConfigurationData = UserDefaults.standard.object(forKey: PreferencesController.Keys.layoutConfiguration.rawValue) as? Data,
           let layoutConfiguration = try? PropertyListDecoder().decode(LayoutConfiguration.self, from: layoutConfigurationData) {
            return layoutConfiguration
        } else {
            return LayoutConfiguration(type: .double)
        }
    }
    public static var isCurrentSlideDisplayed: Bool {
        return layoutConfiguration.slides[...(layoutConfiguration.type.slideCount-1)].contains(.current)
    }
    public static var isNextSlidePreviewDisplayed: Bool {
        return layoutConfiguration.slides[...(layoutConfiguration.type.slideCount-1)].contains(.next)
    }
    public static var areNotesDisplayed: Bool {
        return layoutConfiguration.slides[...(layoutConfiguration.type.slideCount-1)].contains(.notes)
    }
    
    public private(set) static var areLayoutChangesEnabled: Bool = true
    
    public static var isCurtainDisplayed: Bool {
        return DisplayController.isBlackCurtainDisplayed || DisplayController.isWhiteCurtainDisplayed
    }
    
    public private(set) static var pointerAppearance: PointerAppearance = .cursor
    public private(set) static var pointerAppearanceConfiguration: PointerView.Configuration = PointerView.cursor
    
    private static let individualPointerKey = "individualPointerKey"
    public private(set) static var individualPointer: PointerView.Configuration {
        get {
            if let configData = UserDefaults.standard.object(forKey: individualPointerKey) as? Data {
                if let config = try? JSONDecoder().decode(PointerView.Configuration.self, from: configData) {
                    return config
                }
            }
            // Returns target pointer as default, when no UserDefaults object is found
            return PointerView.target
        }
        set {
            if let encoded = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(encoded, forKey: individualPointerKey)
            }
        }
    }
    
    
    
    
    // MARK: - Setters
    
    /// A bare number is a percentage. Allow an exact fraction for layouts such as 2:1.
    static func parseNotesFraction(_ text: String) -> CGFloat? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let fraction: Double
        if let slash = input.firstIndex(of: "/") {
            guard let notes = Double(input[..<slash].trimmingCharacters(in: .whitespaces)),
                  let total = Double(input[input.index(after: slash)...].trimmingCharacters(in: .whitespaces)),
                  notes > 0, total > notes else { return nil }
            fraction = notes / total
        } else {
            let number = input.hasSuffix("%") ? String(input.dropLast()) : input
            guard let percent = Double(number.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) else { return nil }
            fraction = percent / 100
        }
        guard fraction > 0, fraction < 1 else { return nil }
        return CGFloat(fraction)
    }

    /** Publish the side and size together so every view sees the same split. */
    public static func setNotesPosition(_ position: NotesPosition, fraction: CGFloat = notesFraction, sender: Any) {
        notesPosition = position
        notesFraction = fraction > 0 && fraction < 1 ? fraction : defaultNotesFraction
        NotificationCenter.default.post(name: .didChangeNotesPosition, object: sender)
    }
    
    
    /** Changes display notes to the opposite and sends notification, that this property changed. */
    public static func switchDisplayNotes(sender: Any) {
        setDisplayNotes(!areNotesDisplayed, sender: sender)
    }
    
    
    /** Sends a notification, that the display notes property was changed. */
    public static func setDisplayNotes(_ shouldDisplay: Bool, sender: Any) {
        guard areLayoutChangesEnabled else { return }
        
        // Modify and update layoutConfiguration
        var newLayoutConfiguration = self.layoutConfiguration
        if shouldDisplay {
            newLayoutConfiguration.showSlide(slide: .notes)
        } else {
            newLayoutConfiguration.hideSlide(slide: .notes)
        }
        
        setLayoutConfiguration(newLayoutConfiguration, sender: sender)
    }
    
    
    /** Sends a notification, that the display black curtain property was changed. */
    private static func setDisplayBlackCurtain(_ shouldDisplay: Bool, sender: Any) {
        isBlackCurtainDisplayed = shouldDisplay
        NotificationCenter.default.post(name: .didChangeDisplayBlackCurtain, object: sender)
    }
    
    
    /** Sends a notification, that the display white curtain property was changed. */
    private static func setDisplayWhiteCurtain(_ shouldDisplay: Bool, sender: Any) {
        isWhiteCurtainDisplayed = shouldDisplay
        NotificationCenter.default.post(name: .didChangeDisplayWhiteCurtain, object: sender)
    }
    
    
    /**
     Sends a notification, that the display black/white curtain property was changed.
     
     * Switch on **black** curtain: Switches on **black** and switch off **white** if displayed.
     * Switch on **white** curtain: Switches on **white** and switch off **black** if displayed.
     * Switch to **none** curtain: Switches off both **white** and **black** if displayed.
    */
    public static func setDisplayCurtain(_ displayMode: CurtainDisplayMode, sender: Any) {
        switch displayMode {
        case .black:
            // Turn off white curtain if displayed
            if isWhiteCurtainDisplayed {
                setDisplayWhiteCurtain(false, sender: sender)
            }
            setDisplayBlackCurtain(true, sender: sender)
            
        case .white:
            // Turn off black curtain if display
            if isBlackCurtainDisplayed {
                setDisplayBlackCurtain(false, sender: sender)
            }
            setDisplayWhiteCurtain(true, sender: sender)
        
        case .none:
            // Turn off either curtain
            if isBlackCurtainDisplayed {
                setDisplayBlackCurtain(false, sender: sender)
            }
            if isWhiteCurtainDisplayed {
                setDisplayWhiteCurtain(false, sender: sender)
            }
        }
        
        // Send a notification that the property for display black or white curtain changed
        NotificationCenter.default.post(name: .didChangeDisplayCurtain, object: self)
    }
    
    
    /** Changes display black curtain to the opposite and sends notification, that this property changed. */
    public static func switchDisplayBlackCurtain(sender: Any) {
        if isBlackCurtainDisplayed {
            setDisplayCurtain(.none, sender: sender)
        } else {
            setDisplayCurtain(.black, sender: sender)
        }
    }
    
    
    /** Changes display white curtain to the opposite and sends notification, that this property changed. */
    public static func switchDisplayWhiteCurtain(sender: Any) {
        if isWhiteCurtainDisplayed {
            setDisplayCurtain(.none, sender: sender)
        } else {
            setDisplayCurtain(.white, sender: sender)
        }
    }
    
    
    /** Sends a notification, that the display navigator property was changed. */
    public static func setDisplayNavigator(_ shouldDisplay: Bool, sender: Any) {
        guard areLayoutChangesEnabled else { return }
        
        isNavigatorDisplayed = shouldDisplay
        NotificationCenter.default.post(name: .didChangeDisplayNavigator, object: sender)
    }
    
    
    /** Changes display navigator to the opposite and sends notification, that this property changed. */
    public static func switchDisplayNavigator(sender: Any) {
        setDisplayNavigator(!isNavigatorDisplayed, sender: sender)
    }
    
    
    /** Sends a notification, that the display current slide property was changed. */
    public static func setDisplayCurrentSlide(_ shouldDisplay: Bool, sender: Any) {
        guard areLayoutChangesEnabled else { return }
        
        // Modify and update layoutConfiguration
        var newLayoutConfiguration = self.layoutConfiguration
        if shouldDisplay {
            newLayoutConfiguration.showSlide(slide: .current)
        } else {
            newLayoutConfiguration.hideSlide(slide: .current)
        }
        
        setLayoutConfiguration(newLayoutConfiguration, sender: sender)
    }
    
    
    /** Sends a notification, that the preview next slide property was changed. */
    public static func setDisplayNextSlidePreview(_ shouldDisplay: Bool, sender: Any) {
        guard areLayoutChangesEnabled else { return }
        
        // Modify and update layoutConfiguration
        var newLayoutConfiguration = self.layoutConfiguration
        if shouldDisplay {
            newLayoutConfiguration.showSlide(slide: .next)
        } else {
            newLayoutConfiguration.hideSlide(slide: .next)
        }
        
        setLayoutConfiguration(newLayoutConfiguration, sender: sender)
    }
    
    
    /** Changes display current slide to the opposite and sends notification, that this property changed. */
    public static func switchDisplayCurrentSlide(sender: Any) {
        setDisplayCurrentSlide(!isCurrentSlideDisplayed, sender: sender)
    }
    
    
    /** Changes preview next slide to the opposite and sends notification, that this property changed. */
    public static func switchDisplayNextSlidePreview(sender: Any) {
        setDisplayNextSlidePreview(!isNextSlidePreviewDisplayed, sender: sender)
    }
    
    
    /** Changes the layout configuration and sends notification, that this property changed. */
    public static func setLayoutConfiguration(_ config: LayoutConfiguration, sender: Any) {
        if let data = try? PropertyListEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: PreferencesController.Keys.layoutConfiguration.rawValue)
            NotificationCenter.default.post(name: .didChangeLayoutConfiguration, object: sender)
            
            // Also notify that the computes properties, depending on layoutConfiguration, changed
            NotificationCenter.default.post(name: .didChangeDisplayCurrentSlide, object: sender)
            NotificationCenter.default.post(name: .didChangeDisplayNextSlidePreview, object: sender)
            NotificationCenter.default.post(name: .didChangeDisplayNotes, object: sender)
        }
    }
    
    
    /** Updates only the layout type of the layout configuration. Sends a notification, that layout configuration changed. */
    public static func setLayoutConfigurationType(_ type: LayoutType, sender: Any) {
        var newLayoutConfiguration = self.layoutConfiguration
        newLayoutConfiguration.type = type
        setLayoutConfiguration(newLayoutConfiguration, sender: sender)
    }
    
    
    /** Sends a notification, that the display pointer property was changed. */
    public static func setDisplayPointer(_ shouldDisplay: Bool, sender: Any) {
        isPointerDisplayed = shouldDisplay
        NotificationCenter.default.post(name: .didChangeDisplayPointer, object: sender)
    }
    
    /** Changes display pointer to the opposite and sends notification, that this property changed. */
    public static func switchDisplayPointer(sender: Any) {
        setDisplayPointer(!isPointerDisplayed, sender: sender)
    }
    
    
    /** Sends a notification, that the pointer appearance property was changed. */
    public static func setPointerAppearance(_ type: PointerAppearance, configuration: PointerView.Configuration, sender: Any) {
        pointerAppearance = type
        pointerAppearanceConfiguration = configuration
        NotificationCenter.default.post(name: .didChangePointerAppearance, object: sender)
    }
    
    
    /** Updates the individual pointer and possibly sends a message, that pointer appearance was changed. */
    public static func setIndividualPointer(_ configuration: PointerView.Configuration, sender: Any) {
        individualPointer = configuration
        // Also set pointer appearance, if it is set to individual
        if pointerAppearance == .individual {
            setPointerAppearance(.individual, configuration: individualPointer, sender: sender)
        }
    }
    
    
    /** Sends a notification, that notes mode was changed. */
    public static func setNotesMode(_ mode: NotesMode, sender: Any) {
        notesMode = mode
        NotificationCenter.default.post(name: .didChangeNotesMode, object: sender)
    }
    
    
    /** Sends a notification, that the display drawings property was changed. */
    public static func setDisplayDrawingTools(_ shouldDisplay: Bool, sender: Any) {
        areDrawingToolsDisplayed = shouldDisplay
        
        // Prevent layout changes
        enableLayoutChanges(!areDrawingToolsDisplayed, sender: self)
        
        // Prevent switching slides when drawing tools are displayed and drawings are not stored between slide changes.
        PageController.enablePageSwitching(!areDrawingToolsDisplayed || PreferencesController.saveDrawings, sender: self)
        
        // Only clear canvas, if drawings should not be stored
        if !PreferencesController.saveDrawings {
            // Clear canvas by storing an empty drawing for the page
            DocumentController.saveDrawing(Drawing(frame: DocumentController.document?.page(at: PageController.currentPage)?.bounds(for: .mediaBox) ?? .zero), at: PageController.currentPage, sender: self)
        }
        
        NotificationCenter.default.post(name: .didChangeDisplayDrawingTools, object: sender)
    }
    
    
    /** Changes display drawings to the opposite and sends notification, that this property changed. */
    public static func switchDisplayDrawingTools(sender: Any) {
        setDisplayDrawingTools(!areDrawingToolsDisplayed, sender: sender)
    }
    
    
    /** Sends a notification, that the enable layout changes property was changed. */
    public static func enableLayoutChanges(_ isEnabled: Bool, sender: Any) {
        areLayoutChangesEnabled = isEnabled
        NotificationCenter.default.post(name: .didChangeLayoutChangesEnabled, object: sender)
    }
    
    
    
    
    // MARK: - Subscribe
    
    /** Subscribes a target to all `.didChangeNotesPosition` notifications sent by `DisplayController`. */
    public static func subscribeNotesPosition(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeNotesPosition, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayNotes` notifications sent by `DisplayController`. */
    public static func subscribeDisplayNotes(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayNotes, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayBlackCurtain` notifications sent by `DisplayController`. */
    public static func subscribeDisplayBlackCurtain(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayBlackCurtain, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayWhiteCurtain` notifications sent by `DisplayController`. */
    public static func subscribeDisplayWhiteCurtain(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayWhiteCurtain, object: nil)
    }
    
    
    /** Target receives notification every time any curtain is displayed or hidden. */
    public static func subscribeDisplayCurtain(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayCurtain, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayNavigator` notifications sent by `DisplayController`. */
    public static func subscribeDisplayNavigator(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayNavigator, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayCurrentSlide` notifications sent by `DisplayController`. */
    public static func subscribeDisplayCurrentSlide(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayCurrentSlide, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayNextSlidePreview` notifications sent by `DisplayController`. */
    public static func subscribePreviewNextSlide(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayNextSlidePreview, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeLayoutConfiguration` notifications sent by `DisplayController`. */
    public static func subscribeLayoutConfiguration(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeLayoutConfiguration, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayPointer` notifications sent by `DisplayController`. */
    public static func subscribeDisplayPointer(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayPointer, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangePointerAppearance` notifications sent by `DisplayController`. */
    public static func subscribePointerAppearance(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangePointerAppearance, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeNotesMode` notifications sent by `DisplayController`. */
    public static func subscribeNotesMode(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeNotesMode, object: nil)
    }
    
    
    /** Subscribes a target to all `.didChangeDisplayDrawingTools` notifications sent by `DisplayController`. */
    public static func subscribeDisplayDrawingTools(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeDisplayDrawingTools, object: nil)
    }
    
    
    public static func subscribeLayoutChangesEnabled(target: Any, action: Selector) {
        NotificationCenter.default.addObserver(target, selector: action, name: .didChangeLayoutChangesEnabled, object: nil)
    }
    
    
    
    
    // MARK: - Unsubscribe
    
    /** Unsubscribes a target from all notifications sent by `DisplayController`. */
    public static func unsubscribe(target: Any) {
        NotificationCenter.default.removeObserver(target, name: .didChangeNotesPosition, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayNotes, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayBlackCurtain, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayWhiteCurtain, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayCurtain, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayNavigator, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayPointer, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangePointerAppearance, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayCurrentSlide, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayNextSlidePreview, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeLayoutConfiguration, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeNotesMode, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeDisplayDrawingTools, object: nil)
        NotificationCenter.default.removeObserver(target, name: .didChangeLayoutChangesEnabled, object: nil)
    }
}




extension Notification.Name {
    static let didChangeNotesPosition = Notification.Name("didChangeNotesPosition")
    static let didChangeDisplayNotes = Notification.Name("didChangeDisplayNotes")
    static let didChangeDisplayBlackCurtain = Notification.Name("didChangeDisplayBlackCurtain")
    static let didChangeDisplayWhiteCurtain = Notification.Name("didChangeDisplayWhiteCurtain")
    static let didChangeDisplayCurtain = Notification.Name("didChangeDisplayCurtain")
    static let didChangeDisplayNavigator = Notification.Name("didChangeDisplayNavigator")
    static let didChangeDisplayCurrentSlide = Notification.Name("didChangeDisplayCurrentSlide")
    static let didChangeDisplayNextSlidePreview = Notification.Name("didChangeDisplayNextSlidePreview")
    static let didChangeLayoutConfiguration = Notification.Name("didChangeLayoutConfiguration")
    static let didChangeDisplayPointer = Notification.Name("didChangeDisplayPointer")
    static let didChangePointerAppearance = Notification.Name("didChangePointerAppearance")
    static let didChangeNotesMode = Notification.Name("didChangeNotesMode")
    static let didChangeDisplayDrawingTools = Notification.Name("didChangeDisplayDrawingTools")
    static let didChangeLayoutChangesEnabled = Notification.Name("didChangeLayoutChangesEnabled")
}




extension DisplayController {
    public struct Configuration: Codable {
        var notesPosition: DisplayController.NotesPosition
        var notesFraction: CGFloat?
        var notesMode: DisplayController.NotesMode
        var isNavigatorDisplayed: Bool
        var isPointerDisplayed: Bool
        var pointerAppearance: PointerAppearance
        var pointerAppearanceConfiguration: PointerView.Configuration
        
        var lastUpdated: Date
    }
    
    
    /**
     Creates a snapshot of the current options in `DisplayController` and returns them as `Configuration` object.
     */
    public static func getCurrentConfiguration() -> Configuration {
        return Configuration(
            notesPosition: notesPosition,
            notesFraction: notesFraction,
            notesMode: notesMode,
            isNavigatorDisplayed: isNavigatorDisplayed,
            isPointerDisplayed: isPointerDisplayed,
            pointerAppearance: pointerAppearance,
            pointerAppearanceConfiguration: pointerAppearanceConfiguration,
            lastUpdated: Date())
    }
    
    
    /**
     Calls the correct method to set everything in `DisplayController` according to the given `Configuration`.
     */
    public static func load(configuration: Configuration) {
        setNotesPosition(configuration.notesPosition, fraction: configuration.notesFraction ?? defaultNotesFraction, sender: self)
        setNotesMode(configuration.notesMode, sender: self)
        setDisplayNavigator(configuration.isNavigatorDisplayed, sender: self)
        setDisplayPointer(configuration.isPointerDisplayed, sender: self)
        setPointerAppearance(configuration.pointerAppearance, configuration: configuration.pointerAppearanceConfiguration, sender: self)
    }
    
    
    /**
     Convenience method which saves the `DisplayController`'s configuration and saves them directly with `ConfigurationController`. Takes the filepath directly from `DocumentController` as the key.
     */
    public static func saveConfiguration() {
        if let documentURL = DocumentController.documentURL {
            ConfigurationController.save(configuration: getCurrentConfiguration(), for: documentURL.absoluteString)
        }
    }
    
    
    /**
     Convenience method which gets directly from the `ConfigurationController` and loads them into `DisplayController`. Takes the filepath directly from `DocumentController` as the key.
     */
    public static func loadConfiguration() {
        if let documentURL = DocumentController.documentURL,
            let configuration = ConfigurationController.getDocumentConfiguration(for: documentURL.absoluteString) {
            load(configuration: configuration)
        }
    }
}
