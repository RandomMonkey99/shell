import Quickshell
import QtQuick

Column {
  spacing: 2

  property string apiKey: "176c379fa6b98e53f2dcdfd4ee24593b"
  property string city: "Geneva"
  property var weatherData: ({})
  property var lastFetch: 0

  function fetchWeather() {
    var now = Date.now()
    if (now - lastFetch < 600000) return // 10 min cache
    lastFetch = now

    var xhr = new XMLHttpRequest()
    var url = "https://api.openweathermap.org/data/2.5/weather?q=" +
              city + "&appid=" + apiKey + "&units=metric"
    xhr.open("GET", url)
    xhr.onreadystatechange = function() {
      if (xhr.readyState === XMLHttpRequest.DONE) {
        if (xhr.status === 200) {
          weatherData = JSON.parse(xhr.responseText)
        } else {
          print("Weather API error:", xhr.status, xhr.statusText)
        }
      }
    }
    xhr.send()
  }

  function isBeforeSunrise() {
    if (!weatherData || !weatherData.sys || !weatherData.sys.sunrise) return false
    var nowSec = Math.floor(Date.now() / 1000)
    return nowSec < weatherData.sys.sunrise
  }

  function weatherIcon(code) {
    var beforeSunrise = isBeforeSunrise()

    if (code >= 200 && code < 300) return ""
    if (code >= 300 && code < 400) return beforeSunrise ? "" : ""
    if (code >= 500 && code < 600) return ""
    if (code >= 600 && code < 700) return ""
    if (code >= 700 && code < 800) return ""
    if (code === 800) return beforeSunrise ? "" : ""
    if (code > 800 && code < 900) return beforeSunrise ? "☁" : "☁"
    return "❓"
  }

  Timer {
    interval: 600000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: fetchWeather()
  }

  Row {
    spacing: 6
    Text {
        text: weatherIcon(weatherData.weather ? weatherData.weather[0].id : 0)
        font.pixelSize: 16
        font.weight: Font.Bold
        color: Colors.md3.primary
    }
    Text {
        text: weatherData.main ? Math.round(weatherData.main.temp) + "°C" : "--"
        font.pixelSize: 16
        font.weight: Font.Bold
        color: Colors.md3.primary
        anchors.verticalCenter: parent.verticalCenter
    }
  }
}
