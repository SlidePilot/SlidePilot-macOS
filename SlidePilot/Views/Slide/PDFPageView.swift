//
//  PDFPageView.swift
//  SlidePilot
//
//  Created by Pascal Braband on 23.03.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import PDFKit
import AVKit
import AVFoundation


class PDFPageView: NSImageView {
    
    var players = [AVPlayer]()
    var playerViews = [ConnectedPlayer]()
    var areVideoPlayerControlsEnabled: Bool = true
    var connectToCurrentPlayer: Bool = false
    
    
    enum DisplayMode: Hashable {
        enum Section { case notes, presentation }

        case full
        case split(notesEdge: CGRectEdge, fraction: CGFloat, section: Section)

        /// Divide in display coordinates: "right" means the viewer's right even on rotated pages.
        func displayBounds(for page: PDFPage) -> CGRect {
            let bounds = page.bounds(for: .mediaBox).applying(page.transform(for: .mediaBox))
            guard case let .split(edge, fraction, section) = self else { return bounds }
            let length = edge == .minXEdge || edge == .maxXEdge ? bounds.width : bounds.height
            let parts = bounds.divided(atDistance: length * fraction, from: edge)
            return section == .notes ? parts.slice : parts.remainder
        }

        /// Annotations and drawings use unrotated PDF page coordinates.
        func getBounds(for page: PDFPage) -> CGRect {
            displayBounds(for: page).applying(page.transform(for: .mediaBox).inverted())
        }
    }


    private(set) var pdfDocument: PDFDocument?
    private(set) var displayMode: DisplayMode = .full
    private(set) var currentPage: Int = 0
    
    var areLinksEnabled: Bool = true {
        didSet {
            self.window?.invalidateCursorRects(for: self)
        }
    }
    
    /** Enabling this property will automatically set a height constraint, relative to the width constraint using the current images aspect ratio. */
    var isAutoAspectRatioConstraintEnabled = false
    var aspectRatioConstraint: NSLayoutConstraint?
    
    override var image: NSImage? {
        didSet {
            if isAutoAspectRatioConstraintEnabled {
                updateAspectRatio()
            }
        }
    }
    
    
    public func setDocument(_ document: PDFDocument?, mode displayMode: DisplayMode = .full, at currentPage: Int = 0) {
        self.pdfDocument = document
        self.displayMode = displayMode
        self.currentPage = currentPage
        RenderCache.shared.document = document
        reload()
    }
    
    
    public func setDisplayMode(_ displayMode: DisplayMode) {
        self.displayMode = displayMode
        reload()
    }
    
    
    public func setCurrentPage(_ currentPage: Int) {
        self.currentPage = currentPage
        reload()
    }
    
    
    public func pageForward() {
        guard currentPage + 1 < (pdfDocument?.pageCount ?? -1) else { return }
        currentPage = currentPage + 1
        reload()
    }
    
    
    public func pageBackward() {
        guard currentPage - 1 >= 0 else { return }
        currentPage = currentPage - 1
        reload()
    }
    
    
    private func reload() {
        // Get current page
        guard pdfDocument != nil else { removeMovies(); image = nil; return }
        guard currentPage >= 0, currentPage < (pdfDocument?.pageCount ?? -1) else { removeMovies(); image = nil; return }
        
        // Create NSImage from page
        guard let pdfImage = RenderCache.shared.getPage(at: currentPage, for: pdfDocument!, mode: self.displayMode, priority: .fast) else { return }
        
        // Display image
        crossfadeIfNeeded()
        self.imageScaling = .scaleProportionallyUpOrDown
        self.image = pdfImage
        
        // Update cursor rects
        self.window?.invalidateCursorRects(for: self)
        
        // Show videos
        embedVideo()
    }
    
    
    private var movieBounds = [CGRect]()
    /// Per entry of `players`: its file and whether its page autostarts it.
    private var movieURLs = [URL]()
    private var movieAutostart = [Bool]()
    private var movieGeneration = 0
    private var loopObservers = [NSObjectProtocol]()

    private func removeMovies() {
        movieGeneration += 1
        // A connected audience view must not pause the presenter's shared player.
        if !connectToCurrentPlayer {
            players.forEach { $0.pause() }
            if ConnectedPlayer.sharedPlayers?.contains(where: { shared in
                players.contains(where: { $0 === shared })
            }) == true {
                ConnectedPlayer.sharedPlayers = []
            }
        }
        let retiredPlayers = players
        let retiredViews = playerViews
        playerViews.forEach {
            if let responder = window?.firstResponder as? NSView,
               responder === $0 || responder.isDescendant(of: $0) {
                window?.makeFirstResponder(window)
            }
            $0.removeFromSuperview()
        }
        // Let the page-change notification finish before AVKit tears down its
        // media pipeline. Retain both views and players until the next turn.
        DispatchQueue.main.async {
            withExtendedLifetime(retiredPlayers) {}
            withExtendedLifetime(retiredViews) {}
        }
        loopObservers.forEach { NotificationCenter.default.removeObserver($0) }
        loopObservers.removeAll()
        players.removeAll()
        playerViews.removeAll()
        movieBounds.removeAll()
        movieURLs.removeAll()
        movieAutostart.removeAll()
    }

    private func embedVideo() {
        // Previews remain PDF posters; only the current slide gets live players.
        guard currentPage == PageController.currentPage,
              let document = pdfDocument,
              let page = document.page(at: currentPage) else { removeMovies(); return }
        // Overlay builds (e.g. beamer \pause) repeat the same movie at the same
        // place on consecutive pages. Keep those players, so the movie neither
        // restarts nor flashes black at every build step.
        let movies = pageMovies(on: page)
        if !players.isEmpty, movies.count == players.count,
           zip(movies, zip(movieURLs, movieBounds)).allSatisfy({ movie, old in
               movie.url == old.0 && Self.sameRect(movie.bounds, old.1)
           }) {
            let previousAutostart = movieAutostart
            movieAutostart = movies.map { $0.autostart }
            layoutMovies()
            startAutostartMovies(previouslyStarted: previousAutostart)
            return
        }
        removeMovies()
        let generation = movieGeneration
        DispatchQueue.main.async { [weak self, weak document] in
            guard let self = self, let document = document,
                  self.movieGeneration == generation,
                  self.pdfDocument === document,
                  self.currentPage == PageController.currentPage else { return }
            self.installMovies()
        }
    }

    private func pageMovies(on page: PDFPage) -> [(bounds: CGRect, url: URL, autostart: Bool, loop: Bool)] {
        let visibleBounds = displayMode.getBounds(for: page)
        return page.movieResources().compactMap { movie in
            guard visibleBounds.intersects(movie.bounds),
                  let url = PDFMovieFiles.shared.url(for: movie.file, document: pdfDocument) else { return nil }
            return (movie.bounds, url, movie.autostart, movie.loop)
        }
    }

    private static func sameRect(_ a: CGRect, _ b: CGRect) -> Bool {
        return abs(a.minX - b.minX) < 0.5 && abs(a.minY - b.minY) < 0.5
            && abs(a.width - b.width) < 0.5 && abs(a.height - b.height) < 0.5
    }

    /// This view owns playback; connected views mirror it.
    private var isPlaybackOwner: Bool {
        return currentPage == PageController.currentPage && !connectToCurrentPlayer
            && DisplayController.notesPosition.displayModeForPresentation() == displayMode
    }

    /// Plays the movies whose page asks for it when opened (beamer `\movie[autostart]`),
    /// unless the previous build step of the same movie already did. An autostart
    /// on a later build step thus starts a paused movie on the next click.
    private func startAutostartMovies(previouslyStarted: [Bool]) {
        // Only the shared owner plays, so connected views never double the audio.
        guard isPlaybackOwner else { return }
        for (index, player) in players.enumerated()
        where movieAutostart[index] && !(index < previouslyStarted.count && previouslyStarted[index]) {
            if let item = player.currentItem, item.duration.isNumeric,
               CMTimeCompare(item.currentTime(), item.duration) >= 0 {
                player.seek(to: .zero)
            }
            player.play()
        }
    }

    private func installMovies() {
        guard let page = pdfDocument?.page(at: currentPage) else { return }
        for movie in pageMovies(on: page) {
            let player = AVPlayer(url: movie.url)
            let playerView = ConnectedPlayer()
            playerView.player = player
            playerView.areControlsEnabled = areVideoPlayerControlsEnabled
            addSubview(playerView, positioned: .below, relativeTo: coverView)
            playerView.connectToSharedPlayer = connectToCurrentPlayer
            players.append(player)
            playerViews.append(playerView)
            movieBounds.append(movie.bounds)
            movieURLs.append(movie.url)
            movieAutostart.append(movie.autostart)
            if movie.loop {
                // Rewind at the end; removeMovies drops the observer on slide change.
                player.actionAtItemEnd = .none
                loopObservers.append(NotificationCenter.default.addObserver(
                    forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { [weak player] _ in
                        player?.seek(to: .zero)
                        player?.play()
                })
            }
        }
        layoutMovies()
        if isPlaybackOwner {
            ConnectedPlayer.sharedPlayers = players
        }
        startAutostartMovies(previouslyStarted: [])
    }

    override func layout() {
        super.layout()
        layoutMovies()
    }

    private func layoutMovies() {
        guard let page = pdfDocument?.page(at: currentPage) else { return }
        let imageFrame = imageRect()
        for (view, rect) in zip(playerViews, movieBounds) {
            let relative = page.relativeBoundsInSection(for: rect, displayMode: displayMode)
            view.frame = CGRect(x: imageFrame.minX + relative.minX * imageFrame.width,
                                y: imageFrame.minY + relative.minY * imageFrame.height,
                                width: relative.width * imageFrame.width,
                                height: relative.height * imageFrame.height)
        }
    }

    private let crossfadeDuration: CFTimeInterval = 0.6
    private let crossfadeAnimationKey: String = "crossfade"
    /** Setting this value to true will add a crossfade when changing the views image. */
    var crossfadeEnabled: Bool = false
    
    func crossfadeIfNeeded() {
        if crossfadeEnabled {
            let crossfadeAnimation = CATransition()
            crossfadeAnimation.duration = crossfadeDuration
            crossfadeAnimation.type = .fade
            crossfadeAnimation.timingFunction = CAMediaTimingFunction(name: CAMediaTimingFunctionName.easeInEaseOut)
            self.layer?.add(crossfadeAnimation, forKey: crossfadeAnimationKey)
        }
    }
    
    
    
    
    private func updateAspectRatio() {
        if aspectRatioConstraint != nil {
            self.removeConstraint(aspectRatioConstraint!)
        }
        
        // Add aspect ratio constraint based on the current images size
        guard let imageSize = image?.size else { return }
        let aspectRatio = imageSize.height / imageSize.width
        aspectRatioConstraint = NSLayoutConstraint(item: self, attribute: .height, relatedBy: .equal, toItem: self, attribute: .width, multiplier: aspectRatio, constant: 0.0)
        self.addConstraint(aspectRatioConstraint!)

    }
    
    
    override func resetCursorRects() {
        super.resetCursorRects()
        
        // Check if links are enabled
        if areLinksEnabled {
            // Add cursor rects for annotation
            addAnnotationCursorRects()
        }
    }
    
    
    /** Adds cursor rect for where clickable annotations are. */
    private func addAnnotationCursorRects() {
        // Extract annotations
        guard let page = pdfDocument?.page(at: currentPage) else { return }
        
        // Add cursor rects for each annotation
        for annotation in page.annotations {
            // Only add cursor rect for link annotations
            guard annotation.type == "Link" else { continue }
            
            // Calculate relative bounds on PDF page in desired section (determined by displayMode)
            let relativeBoundsInSection = page.relativeBoundsInSection(for: annotation.bounds, displayMode: self.displayMode)
            
            // Only continue, if annotation intersects with displayed page section
            let isInDisplayBounds = (0...1).contains(relativeBoundsInSection.minX) && (0...1).contains(relativeBoundsInSection.minY)
            guard isInDisplayBounds else { continue }
            
            // Translate relative annotations bounds to PDF image bounds
            let imageFrame = imageRect()
            let annotationBoundsInImage = NSRect(x: relativeBoundsInSection.origin.x * imageFrame.width,
                                                 y: relativeBoundsInSection.origin.y * imageFrame.height,
                                                 width: relativeBoundsInSection.width * imageFrame.width,
                                                 height: relativeBoundsInSection.height * imageFrame.height)
            
            // Translate the annotation bounds position to self view frame
            let annotationBoundsInView = NSRect(x: annotationBoundsInImage.origin.x + imageFrame.origin.x,
                                                y: annotationBoundsInImage.origin.y + imageFrame.origin.y,
                                                width: annotationBoundsInImage.width,
                                                height: annotationBoundsInImage.height)
            
            // TODO: Clip cursor rect to imageFrame, same with clicking
            addCursorRect(annotationBoundsInView, cursor: .pointingHand)
        }
    }
    
    
    override func mouseDown(with event: NSEvent) {
        // Only continue if links are enabled
        guard areLinksEnabled else { super.mouseDown(with: event); return }
        
        // Get the corresponding PDF page
        guard let page = pdfDocument?.page(at: currentPage) else { super.mouseDown(with: event); return }
        
        // Calculate the point in relativity to this views origin
        guard let pointInView = self.window?.contentView?.convert(event.locationInWindow, to: self) else { super.mouseDown(with: event); return }
        
        // Only continue if click is inside of imageFrame
        let imageFrame = imageRect()
        guard imageFrame.contains(pointInView) else { super.mouseDown(with: event); return }
        
        // Calculate the absolute point on the displayed PDF image
        let pointInImage = NSPoint(x: pointInView.x - imageFrame.origin.x, y: pointInView.y - imageFrame.origin.y)
        
        // Calculate the relative point on the displayed section of the PDF page
        let relativePointInSection = NSPoint(x: pointInImage.x / imageFrame.width , y: pointInImage.y / imageFrame.height)
        
        // Calculate the absolute point on the PDF page from the relative point in the section
        let pointOnPage = page.pointFromRelativeInSection(for: relativePointInSection, displayMode: self.displayMode)
        
        // Get annotation for click position
        guard let annotation = pdfDocument?.page(at: currentPage)?.annotation(at: pointOnPage) else { super.mouseDown(with: event); return }
        
        
        // Handle clicking on annotation
        
        // Go to document page
        if let goToAction = annotation.action as? PDFActionGoTo {
            guard let destPage = goToAction.destination.page else { super.mouseDown(with: event); return }
            guard let destPageIndex = pdfDocument?.index(for: destPage) else { super.mouseDown(with: event); return }
            PageController.selectPage(at: destPageIndex, sender: self)
        }
        
        // Open web page
        else if let urlAction = annotation.action as? PDFActionURL {
            guard let url = urlAction.url else { return }
            // Open url in browser
            if #available(OSX 10.15, *) {
                let openConfig = NSWorkspace.OpenConfiguration()
                openConfig.addsToRecentItems = true
                NSWorkspace.shared.open(url, configuration: openConfig, completionHandler: nil)
            } else {
                NSWorkspace.shared.open(url)
            }
        }
    }
    
    
    // MARK: - Alternative Display and Cover
    
    public func displayBlank() {
        removeMovies()
        let size = pdfDocument?.page(at: 0).map { displayMode.displayBounds(for: $0).size }
        self.image = NSColor.black.image(of: size ?? NSSize(width: 1, height: 1))
    }
    
    
    private var coverView: NSView?
    
    private func addCover() {
        uncover()
        self.coverView = NSView(frame: .zero)
        self.coverView?.translatesAutoresizingMaskIntoConstraints = false
        self.addSubview(coverView!)
        self.addConstraints([NSLayoutConstraint(item: coverView!, attribute: .left, relatedBy: .equal, toItem: self, attribute: .left, multiplier: 1.0, constant: 0.0),
        NSLayoutConstraint(item: coverView!, attribute: .right, relatedBy: .equal, toItem: self, attribute: .right, multiplier: 1.0, constant: 0.0),
        NSLayoutConstraint(item: coverView!, attribute: .bottom, relatedBy: .equal, toItem: self, attribute: .bottom, multiplier: 1.0, constant: 0.0),
        NSLayoutConstraint(item: coverView!, attribute: .top, relatedBy: .equal, toItem: self, attribute: .top, multiplier: 1.0, constant: 0.0)])
    }
    
    
    public var isCoveredWhite: Bool = false
    
    /** Covers the view with a white screen */
    public func coverWhite() {
        addCover()
        self.coverView?.wantsLayer = true
        self.coverView?.layer?.backgroundColor = NSColor.white.cgColor
        isCoveredWhite = true
    }
    
    
    public var isCoveredBlack: Bool = false
    
    /** Covers the view with a black screen */
    public func coverBlack() {
        addCover()
        self.coverView?.wantsLayer = true
        self.coverView?.layer?.backgroundColor = NSColor.black.cgColor
        isCoveredBlack = true
    }
    
    
    public func uncover() {
        coverView?.removeFromSuperview()
        coverView = nil
        isCoveredWhite = false
        isCoveredBlack = false
    }
}

