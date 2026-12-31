import Quickshell
import QtQuick

Column {
  id: weatherRoot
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
              encodeURIComponent(city) + "&appid=" + apiKey + "&units=metric"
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

  function isNightTime() {
    if (!weatherData || !weatherData.sys) return false
    var nowSec = Math.floor(Date.now() / 1000)
    if (weatherData.sys.sunrise && nowSec < weatherData.sys.sunrise) return true
    if (weatherData.sys.sunset && nowSec > weatherData.sys.sunset) return true
    return false
  }

  function weatherIcon(code) {
    if (!code) return "cloud_off"
    var night = isNightTime()

    if (code >= 200 && code < 300) return "thunderstorm"
    if (code >= 300 && code < 400) return night ? "nights_stay" : "rainy"
    if (code >= 500 && code < 600) return "rainy"
    if (code >= 600 && code < 700) return "weather_snowy"
    if (code >= 700 && code < 800) return "foggy"
    if (code === 800) return night ? "clear_night" : "clear_day"
    if (code > 800 && code < 900) return night ? "partly_cloudy_night" : "partly_cloudy_day"
    return "help"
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

    Icon {
      anchors.verticalCenter: parent.verticalCenter
      name: weatherRoot.weatherIcon(
        (weatherRoot.weatherData.weather && weatherRoot.weatherData.weather.length > 0)
          ? weatherRoot.weatherData.weather[0].id
          : 0
      )
      size: 18
      filled: true
      color: Colors.md3.primary
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      text: weatherRoot.weatherData.main ? Math.round(weatherRoot.weatherData.main.temp) + "°C" : "--"
      font.pixelSize: 16
      font.weight: Font.Bold
      color: Colors.md3.primary
    }
  }
}
