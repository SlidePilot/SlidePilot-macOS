# SlidePilot for macOS

<p align="center">
  <img width=120 src="https://slidepilotapp.com/img/appicon.svg"/>
</p>
<p align="center">
  <strong>PDF Presentation Tool for macOS, perfect for LaTex Beamer presentations 🖥</strong>
</p>

This is the issue, feature and feedback tracking repository for SlidePilot on macOS. 
This is the source code of the SlidePilot app. If you want to report bugs, improvements, feature requests or anything else, feel free to open a new issue.

Feel free to contribute to this app. When contributing, please be aware that this repository uses the **git flow** pattern.

## Download
SlidePilot for macOS is available on [slidepilotapp.com](https://www.slidepilotapp.com/?utm_source=GitHub&utm_medium=Social&utm_campaign=Static)

## Beamer slides with notes

For slides and notes on the same PDF page, choose the notes side under **Notes → Split Position**, then choose **Notes Size…** in the same submenu. Enter the share of the **whole PDF page** occupied by notes, as a percentage or fraction. For example, if the slide is twice as wide as the notes on its right, choose **Right** and enter `1/3`. For top or bottom notes, the fraction applies to the page height.

To see the notes on the presenter display, choose **Notes → Notes Mode → Split** and enable **Notes → Show Notes**. SlidePilot remembers the size per PDF. The default is `50%`. Choose **None** under **Split Position** to show the full page.

## Movies in PDF slides

SlidePilot plays PDF `Movie` annotations directly on the slide using native playback controls. Movies may reference a file beside the PDF (including filenames with spaces), an absolute file path, an HTTP(S) URL, or an embedded file specification. Presenter and audience views share playback. Changing slides stops the previous movie. A movie inserted with Beamer's `\movie[autostart]{poster}{file}` (from the `multimedia` package) starts playing as soon as its slide is shown. Add `loop` (or `repeat`) to replay the movie until you leave the slide, e.g. `\movie[autostart,loop]{poster}{file}`.

Use a movie format supported by macOS AVPlayer, such as H.264 video in an MP4 container. PDFs that use Flash or `RichMedia` annotations are not supported by this implementation.

## Contribution
Please read the [contribution guidlines](CONTRIBUTING.md) before contributing to the code.

## Links
- [Documentation](https://slidepilot.gitbook.io/slidepilot/)
- [Features & Changelog](https://slidepilot.gitbook.io/slidepilot/changelog)
- [Release Plan](https://slidepilot.gitbook.io/slidepilot/release-plan)

## FAQ

* **What is SlidePilot?**
> SlidePilot was developed for great presentation of LaTex generated presentation PDFs on macOS, especially for the Beamer class. But SlidePilot works great with other PDF presentations as well.

* **How do I report a bug?**
> If you've found a bug, we are more than happy if you report it.
> You can do so by opening an issue in this repository or by writing an email.

* **Can I request new features?**
> Of course! New ideas which improve SlidePilot are always welcome. Feel free to open an issue in this repository or shoot us an [email](mailto:SlidePilot<info@slidepilotapp.com>).

* **How can I stay up to date?**
> If you want to know the latest news about SlidePilot, subscribe to our [newsletter](https://slidepilotapp.us8.list-manage.com/subscribe/post?u=b76c3249644cb91c7a2e50596&id=049e8f25ef).
