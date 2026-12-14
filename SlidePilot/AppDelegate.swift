//
//  AppDelegate.swift
//  SlidePilot
//
//  Created by Pascal Braband on 23.03.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import PDFKit
import Preferences

@NSApplicationMain
class AppDelegate: NSObject, NSApplicationDelegate {
    
    // MARK: - Properties
    /** Indicates, whether the timer should be started on slide change. */
    var shouldStartTimerOnSlideChange = true
    
    
    // MARK: - Menu Outlets
    @IBOutlet weak var previousSlideItem: NSMenuItem!
    @IBOutlet weak var nextSlideItem: NSMenuItem!
    
    @IBOutlet weak var showNavigatorItem: NSMenuItem!
    @IBOutlet weak var showCurrentSlideItem: NSMenuItem!
    @IBOutlet weak var previewNextSlideItem: NSMenuItem!
    @IBOutlet weak var displayBlackCurtainItem: NSMenuItem!
    @IBOutlet weak var displayWhiteCurtainItem: NSMenuItem!
    @IBOutlet weak var showPointerItem: NSMenuItem!
    @IBOutlet weak var showNotesItem: NSMenuItem!
    
    @IBOutlet weak var pointerAppearanceMenu: NSMenu!
    @IBOutlet weak var pointerAppearanceHandItem: NSMenuItem!
    @IBOutlet weak var pointerAppearanceCursorItem: NSMenuItem!
    @IBOutlet weak var pointerAppearanceDotItem: NSMenuItem!
    @IBOutlet weak var pointerAppearanceCircleItem: NSMenuItem!
    @IBOutlet weak var pointerAppearanceTargetItem: NSMenuItem!
    @IBOutlet weak var pointerAppearanceTargetColorItem: NSMenuItem!
    @IBOutlet weak var pointerAppearanceIndividualItem: NSMenuItem!
    
    @IBOutlet weak var notesMenu: NSMenu!
    
    @IBOutlet weak var notesModeMenu: NSMenu!
    @IBOutlet weak var notesModeTextItem: NSMenuItem!
    @IBOutlet weak var notesModeSplitItem: NSMenuItem!
    
    @IBOutlet weak var notesPositionMenu: NSMenu!
    @IBOutlet weak var notesPositionNoneItem: NSMenuItem!
    @IBOutlet weak var notesPositionRightItem: NSMenuItem!
    @IBOutlet weak var notesPositionLeftItem: NSMenuItem!
    @IBOutlet weak var notesPositionBottomItem: NSMenuItem!
    @IBOutlet weak var notesPositionTopItem: NSMenuItem!
    @IBOutlet weak var notesSizeItem: NSMenuItem!
    
    @IBOutlet weak var timeModeMenu: NSMenu!
    @IBOutlet weak var stopwatchModeItem: NSMenuItem!
    @IBOutlet weak var timerModeItem: NSMenuItem!
    @IBOutlet weak var setTimerItem: NSMenuItem!
    
    @IBOutlet weak var drawItem: NSMenuItem!
    @IBOutlet weak var clearCanvasItem: NSMenuItem!
    @IBOutlet weak var blankClearCanvasItem: NSMenuItem!
    @IBOutlet weak var blankWhiteCanvasItem: NSMenuItem!
    
    
    // MARK: - Identifiers
    private let presenterWindowIdentifier = NSUserInterfaceItemIdentifier("PresenterWindowID")
    private let presentationWindowIdentifier = NSUserInterfaceItemIdentifier("PresentationWindowID")
    

    lazy var preferencesWindowController = PreferencesWindowController(
        preferencePanes: [
            GeneralPreferencesViewController(),
            LayoutEditorViewController(),
            PointerEditorViewController(),
            RemotePreferencesViewController(),
        ],
        hidesToolbarForSingleItem: false
    )
    

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        // Disable Tabs
        if #available(OSX 10.12, *) {
            NSWindow.allowsAutomaticWindowTabbing = false
        }
        
        // Enable TouchBar
        if #available(OSX 10.12.2, *) {
            NSApplication.shared.isAutomaticCustomizeTouchBarMenuItemEnabled = true
        }
        
        // Count app starts
        AppStartTracker.startup()
        
        // Subscribe to display changes
        DisplayController.subscribeNotesPosition(target: self, action: #selector(notesPositionDidChange(_:)))
        DisplayController.subscribeDisplayNotes(target: self, action: #selector(displayNotesDidChange(_:)))
        DisplayController.subscribeDisplayBlackCurtain(target: self, action: #selector(displayBlackCurtainDidChange(_:)))
        DisplayController.subscribeDisplayWhiteCurtain(target: self, action: #selector(displayWhiteCurtainDidChange(_:)))
        DisplayController.subscribeDisplayNavigator(target: self, action: #selector(displayNavigatorDidChange(_:)))
        DisplayController.subscribeDisplayCurrentSlide(target: self, action: #selector(displayCurrentSlideDidChange(_:)))
        DisplayController.subscribePreviewNextSlide(target: self, action: #selector(displayNextSlidePreviewDidChange(_:)))
        DisplayController.subscribeDisplayPointer(target: self, action: #selector(displayPointerDidChange(_:)))
        DisplayController.subscribePointerAppearance(target: self, action: #selector(pointerAppearanceDidChange(_:)))
        DisplayController.subscribeNotesMode(target: self, action: #selector(notesModeDidChange(_:)))
        DisplayController.subscribeDisplayDrawingTools(target: self, action: #selector(displayDrawingToolsDidChange(_:)))
        DisplayController.subscribeLayoutChangesEnabled(target: self, action: #selector(didChangeLayoutChangesEnabled(_:)))
        
        // Finder can open a PDF before the display observers are registered.
        updateNotesPositionMenu()

        // Set default display options
        DisplayController.setPointerAppearance(.cursor, configuration: PointerView.cursor, sender: self)
        
        // Subscribe to page controller changes
        PageController.subscribePageSwitchingEnabled(target: self, action: #selector(didChangePageSwitchingEnabled(_:)))
        
        // Subscribe to notes file changes
        DocumentController.subscribeRequestOpenNotes(target: self, action: #selector(didRequestOpenNotes(_:)))
        DocumentController.subscribeRequestSaveNotes(target: self, action: #selector(didRequestSaveNotes(_:)))
        DocumentController.subscribeDidEditNotes(target: self, action: #selector(didEditNotes(_:)))
        DocumentController.subscribeDidSaveNotes(target: self, action: #selector(didSaveNotes(_:)))
        DocumentController.subscribeDidOpenNotes(target: self, action: #selector(didOpenNotes(_:)))
        DocumentController.subscribeNewNotes(target: self, action: #selector(didCreateNewNotes(_:)))
        
        // Subscribe to time changes
        TimeController.subscribeTimeMode(target: self, action: #selector(timeModeDidChange(_:)))
        
        // Set default time options
        TimeController.setTimeMode(mode: .stopwatch, sender: self)
        
        // Clean document preferences
        ConfigurationController.cleanUpDocumentConfigurations()
        
        // Apply default preferences
        PreferencesController.applyDefaults()
        
        // Startup RemoteService
        RemoteController.shared.setup()
        
        startup()
    }
    
    
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Wait for saving to be completed until terminating application
        saveUnsavedChanges { (shouldContinue) in
            NSApp.reply(toApplicationShouldTerminate: shouldContinue)
        }
        
        return .terminateLater
    }
    
    
    func applicationWillTerminate(_ notification: Notification) {
        DisplayController.saveConfiguration()
    }
    
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
    
    
    @IBAction func openHelpWebsite(_ sender: Any) {
        if #available(OSX 10.15, *) {
            let openConfig = NSWorkspace.OpenConfiguration()
            openConfig.addsToRecentItems = true
            NSWorkspace.shared.open(URL(string: "http://slidepilot.gitbook.io")!, configuration: openConfig, completionHandler: nil)
        } else {
            NSWorkspace.shared.open(URL(string: "http://slidepilot.gitbook.io")!)
        }
    }

    
    
    
    // MARK: - Window Management
    
    var presenterWindowCtrl: PresenterWindowController?
    var presenterWindow: NSWindow?
    var presenterDisplay: PresenterViewController?
    
    var presentationWindowCtrl: PresentationWindowController?
    var presentationWindow: NSWindow?
    var presentationView: PresentationViewController?
    
    
    func startup() {
        // Show open file dialog if no document is opened
        if DocumentController.document == nil {
            presentOpenFileDialog { (fileUrl) in
                openFile(url: fileUrl)
            }
        }
    }
    
    
    func setupWindows() {
        // Don't setup windows, if everything is already set up
        // If one of the values is not nil, then do setup again
        guard self.presenterWindowCtrl == nil ||
              self.presenterWindow == nil ||
              self.presenterDisplay == nil ||
              self.presentationWindowCtrl == nil ||
              self.presentationWindow == nil ||
              self.presentationView == nil
        else { return }
        
        let storyboard = NSStoryboard(name: "Main", bundle: nil)
        
        // Close both windows to make sure, that none of the windows is displayed twice.
        presenterWindow?.close()
        presentationWindow?.close()
        
        guard let presenterWindowCtrl = storyboard.instantiateController(withIdentifier: .init(stringLiteral: "PresenterWindow")) as? PresenterWindowController else { return }
        guard let presenterWindow = presenterWindowCtrl.window as? PresenterWindow else { return }
        guard let presenterDisplay = presenterWindowCtrl.contentViewController as? PresenterViewController else { return }
        
        guard let presentationWindowCtrl = storyboard.instantiateController(withIdentifier: .init(stringLiteral: "PresentationWindow")) as?
            PresentationWindowController else { return }
        guard let presentationWindow = presentationWindowCtrl.window as? PresentationWindow else { return }
        guard let presentationView = presentationWindowCtrl.contentViewController as? PresentationViewController else { return }
        
        // Observe when windows will close
        NotificationCenter.default.addObserver(self, selector: #selector(windowWillClose(_:)), name: NSWindow.willCloseNotification, object: nil)
        
        // Temporarily disable canBecomeKey so that presentationWindow opens on second screen
        presentationWindow.setCanBecomeKey(false)
        
        // Set window identifiers
        presenterWindow.identifier = presenterWindowIdentifier
        presentationWindow.identifier = presentationWindowIdentifier
        
        NSApp.activate(ignoringOtherApps: true)
        
        // Move window to second screen if possible
        if NSScreen.screens.count >= 2 {
            let secondScreen = NSScreen.screens[1]
            presentationWindow.setFrame(secondScreen.visibleFrame, display: true, animate: true)
            presentationWindow.level = .normal
        }
        
        // Setup communication between the two windows
        presenterDisplay.pointerDelegate = presentationView
        
        // Open Presentation Window in fullscreen
        presentationWindow.orderFront(self)
        presentationWindow.toggleFullScreen(self)
        
        // Open Presenter Display
        presenterWindow.makeKeyAndOrderFront(nil)
        
        presentationWindow.setCanBecomeKey(true)
        
        // Set properties
        self.presenterWindowCtrl = presenterWindowCtrl
        self.presenterWindow = presenterWindow
        self.presenterDisplay = presenterDisplay
        
        self.presentationWindowCtrl = presentationWindowCtrl
        self.presentationWindow = presentationWindow
        self.presentationView = presentationView
    }
    
    
    
    
    // MARK: - Open File
    
    @IBAction func openDocument(_ sender: NSMenuItem) {
        presentOpenFileDialog { (fileUrl) in
            requestOpenFile(url: fileUrl)
        }
    }
    
    
    /** Presents the dialog to open a PDF document. */
    func presentOpenFileDialog(completion: (URL) -> ()) {
        let dialog = NSOpenPanel();

        dialog.title = NSLocalizedString("Choose File", comment: "Title for open file panel.");
        dialog.showsResizeIndicator = true
        dialog.showsHiddenFiles = false
        dialog.canChooseFiles = true
        dialog.canChooseDirectories = false
        dialog.canCreateDirectories = false
        dialog.allowsMultipleSelection = false
        dialog.allowedFileTypes = ["pdf"]

        if (dialog.runModal() == .OK) {
            if let result = dialog.url {
                completion(result)
            }
        }
    }
    
    
    func requestOpenFile(url: URL) {
        // Wait for saving to be completed until opening a new PDF document
        saveUnsavedChanges { (shouldContinue) in
            if shouldContinue {
                self.openFile(url: url)
            }
        }
    }
    
    
    /** Opens the PDF document at the given `URL` in both presenter and presentation window. */
    func openFile(url: URL) {
        setupWindows()
        
        // Save preferences for current document
        DisplayController.saveConfiguration()
        
        NSDocumentController.shared.noteNewRecentDocumentURL(url)
        guard let loaded = PDFLoader.openDocument(at: url) else { return }
        let pdfDocument = loaded.document
        
        // Open document
        DocumentController.setDocument(pdfDocument, url: url, data: loaded.data, sender: self)
        
        // Reset page
        PageController.selectPage(at: 0, sender: self)
        
        // Reset display options
        DisplayController.setDisplayDrawingTools(false, sender: self)
        DisplayController.enableLayoutChanges(true, sender: self)
        PageController.enablePageSwitching(true, sender: self)
        
        DisplayController.setNotesPosition(.none, fraction: DisplayController.defaultNotesFraction, sender: self)
        DisplayController.setNotesMode(.text, sender: self)
        
        // Get notes position from document meta data
        if let metaNotesPosition = pdfDocument.notesPosition() {
            DisplayController.setNotesPosition(metaNotesPosition, sender: self)
            DisplayController.setNotesMode(.split, sender: self)
        }
        
        // Reset stopwatch/timer
        TimeController.resetTime(sender: self)
        
        // Reset property, that timer should start when chaning slide
        shouldStartTimerOnSlideChange = true
        
        // Open the notes document if it can be found
        if let notesURL = searchNotesDocument() {
            let notesDocument = NotesDocument(contentsOf: notesURL, pageCount: DocumentController.document?.pageCount ?? 0)
            DocumentController.didOpenNotes(document: notesDocument, sender: self)
            DisplayController.setDisplayNotes(true, sender: self)
            DisplayController.setNotesMode(.text, sender: self)
        }
        // Create new document otherwise
        else {
            DocumentController.createNewNotesDocument(sender: self)
        }
        
        // Load display options from preferences. This may override the reset behavior done before
        DisplayController.loadConfiguration()
    }
    
    
    /** Checks if a notes file exists for the PDF and returns the URL of it. Returns `nil` if no notes file was found. */
    func searchNotesDocument() -> URL? {
        guard let basePath = DocumentController.documentURL?.deletingPathExtension().path else { return nil }
        
        let fileManager = FileManager.default
        let separators = ["-", "_", " "]
        let names = ["Notes", "notes", "Notizen"]
        let fileExtension = ".rtf"
        
        // Generate different options, example: basePath-Notes.rtf
        // Check if one of them exists and return it
        for separator in separators {
            for name in names {
                let option = basePath + separator + name + fileExtension
                if fileManager.fileExists(atPath: option) {
                    return URL(fileURLWithPath: option)
                }
            }
        }
        
        return nil
    }
    
    
    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        requestOpenFile(url: URL(fileURLWithPath: filename))
        return true
    }
    
    
    /**
     First asks if unsaved changes should be saved and then performs either save or not. Then indicates the completion handler if actions can be continued or not.
     
     - parameters:
        - completion: Completion handler, which receives a `Bool` completion status `shouldContinue`, indicating whether the actual actions can be continued or not.
     */
    func saveUnsavedChanges(completion: @escaping (Bool) -> ()) {
        shouldSaveUnsavedChanges { (shouldSave) in
            // Wait for saving to be completed
            if shouldSave {
                DocumentController.requestSaveNotes(sender: self, completion: { (status) in
                    // If .success, call completion with true. Otherwise false.
                    completion(status == .success)
                })
            }
            // Can continue immediatly, if should not save (i.e. delete unsaved changes)
            else {
                completion(true)
            }
        }
    }
    
    
    /**
     Determines whether unsaved changes should be saved.
     Unsaved changes are always saved if the document has already been saved and has a URL.
     If notes document has no URL, user is asked what to do.
     
     - returns:
     Boolean value indicating, whether to save the unsaved changes or not.
     */
    func shouldSaveUnsavedChanges(completion: @escaping (Bool) -> ()) {
        if let notesDocument = DocumentController.notesDocument {
            // Only proceed if document has been edited
            if notesDocument.isDocumentEdited {
                // Prompt alert if document needs a filename to be saved
                if notesDocument.url == nil {
                    let alert = NSAlert()
                    alert.messageText = NSLocalizedString("Unsaved Changes", comment: "Message for unsaved changes alert.")
                    alert.informativeText = NSLocalizedString("Unsaved Changes Text", comment: "Text for unsaved changes alert.")
                    alert.alertStyle = .warning
                    alert.addButton(withTitle: NSLocalizedString("Save", comment: "Title for save button."))
                    alert.addButton(withTitle: NSLocalizedString("Delete", comment: "Title for delete button."))
                    
                    let res = alert.runModal()
                    if res == .alertFirstButtonReturn {
                        completion(true)
                        return
                    }
                }
                // Always save changes if notes document has already been saved to a file and has a URL to save to
                else {
                    completion(true)
                    return
                }
            }
        }
        completion(false)
    }
    
    
    
    
    // MARK: - Menu Item Actions
    
    @IBAction func exportDrawings(_ sender: NSMenuItem) {
        // This feature is only available for OSX > 10.13. Check that and show error
        guard #available(OSX 10.13, *) else {
            NSAlert.showWarning(
                message: NSLocalizedString("Unsupported Platform", comment: "Message indicating, that the feature is not supported for the user's platform."),
                text: String(format: NSLocalizedString("Unsupported Platform Text", comment: "Text indicating, that the feature is not supported for the user's platform."), "10.13"))
            return
        }
        
        let showFailureAlert = {
            NSAlert.showWarning(
                message: NSLocalizedString("Export Drawings Failure", comment: "Message for export drawings failure alert."),
                text: NSLocalizedString("Export Drawings Failure Text", comment: "Text for export drawings failure alert."))
            return
        }
        
        guard let document = DocumentController.document else { return }
        
        // Compose predefined filename
        var drawingsFilename = "Drawings.pdf"
        if let pdfFilename = DocumentController.documentURL?.deletingPathExtension().lastPathComponent {
            let drawingsString = NSLocalizedString("Drawings", comment: "Drawings filename extension")
            drawingsFilename = pdfFilename + "-" + drawingsString + ".pdf"
            
        }
        
        // Open save panel
        let savePanel = NSSavePanel()
        savePanel.allowedFileTypes = ["pdf"]
        savePanel.canCreateDirectories = true
        savePanel.showsTagField = false
        savePanel.nameFieldStringValue = drawingsFilename
        savePanel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.modalPanelWindow)))
        
        savePanel.begin { (result) in
            if result == .OK {
                var success = false
                if let saveURL = savePanel.url {
                    // Write file to disk
                    guard let drawingsExporter = DrawingsExporter.create(document: document, drawings: DocumentController.drawings) else { showFailureAlert(); return }
                    success = drawingsExporter.write(to: saveURL, progressHandler: { (progress) in
                        print(String(format: "Saving Progress: %.0f %", progress*100))
                    })
                }
                if !success { showFailureAlert() }
            } else {
                showFailureAlert()
            }
        }
    }
    
    @IBAction
    func showPreferences(_ sender: NSMenuItem) {
        preferencesWindowController.show()
    }
    
    
    @IBAction func increaseFontSize(_ sender: NSMenuItem) {
        TextFormatController.increaseFontSize(sender: sender)
    }
    
    
    @IBAction func decreaseFontSize(_ sender: NSMenuItem) {
        TextFormatController.decreaseFontSize(sender: sender)
    }

    
    @IBAction func previousSlide(_ sender: NSMenuItem) {
        PageController.previousPage(sender: self)
    }
    
    
    @IBAction func nextSlide(_ sender: NSMenuItem) {
        PageController.nextPage(sender: self)
        
        startTimerIfNeeded()
    }
    
    
    @IBAction func goBack(_ sender: NSMenuItem) {
        PageController.selectPreviousPage(sender: self)
    }
    
    
    public func startTimerIfNeeded() {
        // If this is the first next slide call for this document, start time automatically
        if shouldStartTimerOnSlideChange {
            shouldStartTimerOnSlideChange = false
            TimeController.setIsRunning(true, sender: self)
        }
    }
    
    
    @IBAction func selectNotesPositionNone(_ sender: NSMenuItem) {
        // Publish changed notes position
        DisplayController.setNotesPosition(.none, sender: self)
    }
    
    
    @IBAction func selectNotesPositionRight(_ sender: NSMenuItem) {
        // Publish changed notes position
        DisplayController.setNotesPosition(.right, sender: self)
    }
    
    
    @IBAction func selectNotesPositionLeft(_ sender: NSMenuItem) {
        // Publish changed notes position
        DisplayController.setNotesPosition(.left, sender: self)
    }
    
    
    @IBAction func selectNotesPositionBottom(_ sender: NSMenuItem) {
        // Publish changed notes position
        DisplayController.setNotesPosition(.bottom, sender: self)
    }
    
    
    @IBAction func selectNotesPositionTop(_ sender: NSMenuItem) {
        // Publish changed notes position
        DisplayController.setNotesPosition(.top, sender: self)
    }
    
    
    @IBAction func editNotesSize(_ sender: NSMenuItem) {
        let alert = NSAlert()
        alert.messageText = sender.title
        alert.informativeText = NSLocalizedString("Notes Size Prompt", comment: "How to specify the notes share of a PDF page")
        alert.addButton(withTitle: NSLocalizedString("OK", comment: "Confirm notes size"))
        alert.addButton(withTitle: NSLocalizedString("Cancel", comment: "Cancel notes size change"))

        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        let current = (Double(DisplayController.notesFraction) * 100).formatted(.number.precision(.fractionLength(0...6))) + "%"
        field.stringValue = current
        alert.accessoryView = field
        alert.window.initialFirstResponder = field

        while alert.runModal() == .alertFirstButtonReturn {
            guard field.stringValue != current else { return }
            if let fraction = DisplayController.parseNotesFraction(field.stringValue) {
                DisplayController.setNotesPosition(DisplayController.notesPosition, fraction: fraction, sender: self)
                return
            }
            alert.alertStyle = .warning
            alert.informativeText = NSLocalizedString("Invalid Notes Size", comment: "Invalid notes share of a PDF page")
            field.selectText(nil)
        }
    }


    @IBAction func showNotes(_ sender: NSMenuItem) {
        DisplayController.switchDisplayNotes(sender: sender)
    }
    
    @IBAction func selectNotesModeText(_ sender: NSMenuItem) {
        DisplayController.setNotesMode(.text, sender: sender)
    }
    
    
    @IBAction func selectNotesModeSplit(_ sender: NSMenuItem) {
        DisplayController.setNotesMode(.split, sender: sender)
    }
    
    
    @IBAction func newNotes(_ sender: NSMenuItem) {
        // Wait for saving to be completed until creating new notes document
        saveUnsavedChanges { (shouldContinue) in
            if shouldContinue {
                DocumentController.createNewNotesDocument(sender: self)
            }
        }
    }
    
    
    @IBAction func saveNotes(_ sender: NSMenuItem) {
        DocumentController.requestSaveNotes(sender: sender)
    }
    
    
    @IBAction func openNotes(_ sender: NSMenuItem) {
        // Wait for saving to be completed until opening new notes document
        saveUnsavedChanges { (shouldContinue) in
            if shouldContinue {
                DocumentController.requestOpenNotes(sender: sender)
            }
        }
    }
    
    
    @IBAction func displayBlackCurtain(_ sender: NSMenuItem) {
        DisplayController.switchDisplayBlackCurtain(sender: sender)
    }
    
    
    @IBAction func displayWhiteCurtain(_ sender: NSMenuItem) {
        DisplayController.switchDisplayWhiteCurtain(sender: sender)
    }
    
    
    @IBAction func openLayoutEditor(_ sender: NSMenuItem) {
        preferencesWindowController.show(preferencePane: .layout)
    }
    
    
    @IBAction func showNavigator(_ sender: NSMenuItem) {
        DisplayController.switchDisplayNavigator(sender: sender)
    }
    
    @IBAction func showCurrentSlide(_ sender: NSMenuItem) {
        DisplayController.switchDisplayCurrentSlide(sender: sender)
    }
    
    @IBAction func previewNextSlide(_ sender: NSMenuItem) {
        DisplayController.switchDisplayNextSlidePreview(sender: sender)
    }
    
    
    @IBAction func showPointer(_ sender: NSMenuItem) {
        DisplayController.switchDisplayPointer(sender: sender)
    }
    
    
    @IBAction func selectPointerAppearanceCursor(_ sender: NSMenuItem) {
        DisplayController.setPointerAppearance(.cursor, configuration: PointerView.cursor, sender: sender)
    }
    
    @IBAction func selectPointerAppearanceHand(_ sender: NSMenuItem) {
        DisplayController.setPointerAppearance(.hand, configuration: PointerView.hand, sender: sender)
    }
    
    
    @IBAction func selectPointerAppearanceDot(_ sender: NSMenuItem) {
        DisplayController.setPointerAppearance(.dot, configuration: PointerView.dot, sender: sender)
    }
    
    
    @IBAction func selectPointerAppearanceCircle(_ sender: NSMenuItem) {
        DisplayController.setPointerAppearance(.circle, configuration: PointerView.circle, sender: sender)
    }
    
    
    @IBAction func selectPointerAppearanceTarget(_ sender: NSMenuItem) {
        DisplayController.setPointerAppearance(.target, configuration: PointerView.target, sender: sender)
    }
    
    
    @IBAction func selectPointerAppearanceTargetColor(_ sender: NSMenuItem) {
        DisplayController.setPointerAppearance(.targetColor, configuration: PointerView.targetColor, sender: sender)
    }
    
    
    @IBAction func selectPointerAppearanceIndividual(_ sender: NSMenuItem) {
        let pointer = DisplayController.individualPointer
        DisplayController.setPointerAppearance(.individual, configuration: pointer, sender: sender)
    }
    
    
    @IBAction func openPointerEditor(_ sender: NSMenuItem) {
        preferencesWindowController.show(preferencePane: .pointer)
    }
    
    @IBAction func selectModeStopwatch(_ sender: NSMenuItem) {
        TimeController.setTimeMode(mode: .stopwatch, sender: self)
    }
    
    
    @IBAction func selectModeTimer(_ sender: NSMenuItem) {
        TimeController.setTimeMode(mode: .timer, sender: self)
    }
    
    
    @IBAction func setTimer(_ sender: NSMenuItem) {
        TimeController.requestSetTimerInterval(sender: self)
    }
    
    
    @IBAction func startStopTime(_ sender: NSMenuItem) {
        TimeController.switchIsRunning(sender: self)
        
        // Don't start time automatically anymore
        shouldStartTimerOnSlideChange = false
    }
    
    
    @IBAction func resetTime(_ sender: NSMenuItem) {
        TimeController.resetTime(sender: self)
    }
    
    
    @IBAction func showDrawTools(_ sender: NSMenuItem) {
        DisplayController.switchDisplayDrawingTools(sender: sender)
    }
    
    
    @IBAction func clearCanvas(_ sender: NSMenuItem) {
        CanvasController.clearCanvas(sender: sender)
    }
    
    
    @IBAction func blankClearCanvas(_ sender: NSMenuItem) {
        CanvasController.setTransparentCanvasBackground(true, sender: sender)
    }
    
    
    @IBAction func blankWhiteCanvas(_ sender: NSMenuItem) {
        CanvasController.setTransparentCanvasBackground(false, sender: sender)
    }
    
    
    
    
    // MARK: - Control Handlers
    
    @objc func notesPositionDidChange(_ notification: Notification) {
        updateNotesPositionMenu()
        if DisplayController.notesPosition == .none, DisplayController.areNotesDisplayed, DisplayController.notesMode == .split {
            DisplayController.setNotesMode(.text, sender: self)
        }
    }


    private func updateNotesPositionMenu() {
        // Turn off all items in notes position menu
        notesPositionMenu.items.forEach({ $0.state = .off })
        notesSizeItem.isEnabled = DisplayController.notesPosition != .none
        
        // Select correct menu item for notes position
        switch DisplayController.notesPosition {
        case .none:
            notesPositionNoneItem.state = .on
        case .right:
            notesPositionRightItem.state = .on
        case .left:
            notesPositionLeftItem.state = .on
        case .bottom:
            notesPositionBottomItem.state = .on
        case .top:
            notesPositionTopItem.state = .on
        }
    }
    
    
    @objc func notesModeDidChange(_ notification: Notification) {
        // Turn off all items in notes mode menu
        notesModeMenu.items.forEach({ $0.state = .off })
        
        // Select correct menu item for notes position
        switch DisplayController.notesMode {
        case .text:
            notesModeTextItem.state = .on
            
            // Reset notes position
            if DisplayController.areNotesDisplayed {
                DisplayController.setNotesPosition(.none, sender: self)
            }
            
        case .split:
            notesModeSplitItem.state = .on
            
            // Select notes position right by default when displaying notes split
            // Only if notes are displayed currently and current note position is none
            if DisplayController.areNotesDisplayed, DisplayController.notesPosition == .none , DisplayController.notesMode == .split{
                DisplayController.setNotesPosition(.right, sender: self)
            }
        }
    }
    
    
    @objc func didRequestOpenNotes(_ notification: Notification) {
        let dialog = NSOpenPanel();

        dialog.title = NSLocalizedString("Choose File", comment: "Title for open file panel.");
        dialog.showsResizeIndicator = true
        dialog.showsHiddenFiles = false
        dialog.canChooseFiles = true
        dialog.canChooseDirectories = false
        dialog.canCreateDirectories = false
        dialog.allowsMultipleSelection = false
        dialog.allowedFileTypes = ["rtf"]

        if (dialog.runModal() == .OK) {
            if let result = dialog.url {
                let notesDocument = NotesDocument(contentsOf: result, pageCount: DocumentController.document?.pageCount ?? 0)
                DocumentController.didOpenNotes(document: notesDocument, sender: self)
            }
        }
    }
    
    
    @objc func didRequestSaveNotes(_ notification: Notification) {
        // Check if document has already been saved, then save it to its url
        if DocumentController.notesDocument?.url != nil {
            let success = DocumentController.notesDocument?.save() ?? false
            DocumentController.didSaveNotes(status: CompletionStatus(success), sender: self)
        }
        
        // If document has not been saved yet, open the save panel
        else {
            // Compose predefined filename
            var notesFilename = "Notes.rtf"
            if let pdfFilename = DocumentController.documentURL?.deletingPathExtension().lastPathComponent {
                let notesString = NSLocalizedString("Notes", comment: "Notes filename extension")
                notesFilename = pdfFilename + "-" + notesString + ".rtf"
                
            }
            
            let savePanel = NSSavePanel()
            savePanel.allowedFileTypes = ["rtf"]
            savePanel.canCreateDirectories = true
            savePanel.showsTagField = false
            savePanel.nameFieldStringValue = notesFilename
            savePanel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.modalPanelWindow)))
            
            savePanel.begin { (result) in
                if result == .OK {
                    var success = false
                    if let saveURL = savePanel.url {
                        // Start export notes to file using NotesAnnotation
                        success = DocumentController.notesDocument?.save(to: saveURL) ?? false
                    }
                    // Send notification, that export finished with success value
                    DocumentController.didSaveNotes(status: CompletionStatus(success), sender: self)
                } else {
                    DocumentController.didSaveNotes(status: .aborted, sender: self)
                }
            }
        }
    }
    
    
    @objc func didEditNotes(_ notification: Notification) {
        presenterWindowCtrl?.setDocumentEdited(true)
    }
    
    
    @objc func didSaveNotes(_ notification: Notification) {
        guard let status = notification.userInfo?["status"] as? CompletionStatus else { return }
        // Only update if saving notes was successfull
        if status == .success {
            presenterWindowCtrl?.setDocumentEdited(false)
        }
    }
    
    
    @objc func didOpenNotes (_ notification: Notification) {
        presenterWindowCtrl?.setDocumentEdited(false)
    }
    
    
    @objc func didCreateNewNotes (_ notification: Notification)  {
        presenterWindowCtrl?.setDocumentEdited(false)
    }
    
    
    @objc func displayNotesDidChange(_ notification: Notification) {
        // Set correct state for display notes menu item
        showNotesItem.state = DisplayController.areNotesDisplayed ? .on : .off
        
        
        // Select notes position right by default when displaying notes split
        // Only if notes are displayed currently and current note position is none
        if DisplayController.areNotesDisplayed, DisplayController.notesPosition == .none , DisplayController.notesMode == .split{
            DisplayController.setNotesPosition(.right, sender: self)
        }
    }
    
    
    @objc func displayBlackCurtainDidChange(_ notification: Notification) {
        // Set correct state for menu item
        displayBlackCurtainItem.state = DisplayController.isBlackCurtainDisplayed ? .on : .off
    }
    
    
    @objc func displayWhiteCurtainDidChange(_ notification: Notification) {
        // Set correct state for menu item
        displayWhiteCurtainItem.state = DisplayController.isWhiteCurtainDisplayed ? .on : .off
    }
    
    
    @objc func displayNavigatorDidChange(_ notification: Notification) {
        // Set correct state for menu item
        showNavigatorItem.state = DisplayController.isNavigatorDisplayed ? .on : .off
    }
    
    
    @objc func displayCurrentSlideDidChange(_ notification: Notification) {
        // Set correct state for menu item
        showCurrentSlideItem.state = DisplayController.isCurrentSlideDisplayed ? .on : .off
    }
    
    
    @objc func displayNextSlidePreviewDidChange(_ notifcation: Notification) {
        // Set correct state for menu item
        previewNextSlideItem.state = DisplayController.isNextSlidePreviewDisplayed ? .on : .off
    }
    
    
    @objc func displayPointerDidChange(_ notification: Notification) {
        // Set correct state for menu item
        showPointerItem.state = DisplayController.isPointerDisplayed ? .on : .off
    }
    
    
    @objc func pointerAppearanceDidChange(_ notification: Notification) {
        // Turn off all items in notes position menu
        pointerAppearanceMenu.items.forEach({ $0.state = .off })
        
        // Select correct menu item for notes position
        switch DisplayController.pointerAppearance {
        case .cursor:
            pointerAppearanceCursorItem.state = .on
        case .hand:
            pointerAppearanceHandItem.state = .on
        break
        case .dot:
            pointerAppearanceDotItem.state = .on
        case .circle:
            pointerAppearanceCircleItem.state = .on
        case .target:
            pointerAppearanceTargetItem.state = .on
        case .targetColor:
            pointerAppearanceTargetColorItem.state = .on
        case .individual:
            pointerAppearanceIndividualItem.state = .on
        }
    }
    
    
    @objc func timeModeDidChange(_ notification: Notification) {
        // Turn off all items in mode menu
        timeModeMenu.items.forEach({ $0.state = .off })
        
        // Select correct menu item for notes position
        // Enable/Disable "Set Timer" menu item
        switch TimeController.timeMode {
        case .stopwatch:
            stopwatchModeItem.state = .on
            setTimerItem.isEnabled = false
        case .timer:
            timerModeItem.state = .on
            setTimerItem.isEnabled = true
        }
        
        TimeController.resetTime(sender: self)
    }
    
    
    @objc func displayDrawingToolsDidChange(_ notification: Notification) {
        drawItem.state = DisplayController.areDrawingToolsDisplayed ? .on : .off
        
        // Enable/Disable corresponding menu items
        clearCanvasItem.isEnabled = DisplayController.areDrawingToolsDisplayed
        blankClearCanvasItem.isEnabled = DisplayController.areDrawingToolsDisplayed
        blankWhiteCanvasItem.isEnabled = DisplayController.areDrawingToolsDisplayed
    }
    
    
    @objc func didChangeLayoutChangesEnabled(_ notification: Notification) {
        // Enable/Disable menu items
        notesMenu.items.forEach({ $0.isEnabled = DisplayController.areLayoutChangesEnabled })
        previewNextSlideItem.isEnabled = DisplayController.areLayoutChangesEnabled
        showNavigatorItem.isEnabled = DisplayController.areLayoutChangesEnabled
    }
    
    
    @objc func didChangePageSwitchingEnabled(_ notification: Notification) {
        // Enable/Disable menu items
        previousSlideItem.isEnabled = PageController.isPageSwitchingEnabled
        nextSlideItem.isEnabled = PageController.isPageSwitchingEnabled
    }
    
    
    @objc func windowWillClose( _ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        
        // Remove references if window is closed
        if window == presenterWindow {
            presenterWindowCtrl = nil
            presenterWindow = nil
            presenterDisplay = nil
        } else if window == presentationWindow {
            presentationWindowCtrl = nil
            presentationWindow = nil
            presentationView = nil
        }
    }
}
