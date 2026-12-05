import QtQuick
import QtQuick.Effects

// Text in the skin's lettering: in capitals when the skin's "uppercase" is on, and with a
// soft glow in the accent colour, like a phosphor screen's, when its "textGlow" is above 0.
// Each one still sets its own font.family and size.
Text {
  font.capitalization: Theme.uppercase ? Font.AllUppercase : Font.MixedCase

  layer.enabled: Theme.textGlow > 0 && visible && text !== ""
  layer.effect: MultiEffect {
    shadowEnabled: true
    shadowColor: Theme.accent
    shadowOpacity: Theme.textGlow
    shadowBlur: 0.45
    shadowHorizontalOffset: 0
    shadowVerticalOffset: 0
    blurMax: 10
    autoPaddingEnabled: true
  }
}
