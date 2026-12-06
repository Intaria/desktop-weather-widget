/**
 * WeatherService.qml — Weather API service layer
 *
 * Usage in main.qml:
 *   WeatherService { id: weatherService; weatherRoot: root }
 */
import QtQuick
import org.kde.plasma.plasmoid

import "js/weather.js" as W

QtObject {
    id: service

    // ── Public interface ──────────────────────────────────────────────────
    /** Reference to the PlasmoidItem root — set from main.qml */
    property var weatherRoot

    // ── Public methods ────────────────────────────────────────────────────

    // Ignores values from removed providers (settings may still hold them)
    function _providerId() {
        var p = Plasmoid.configuration.weatherProvider || "adaptive";
        if (p !== "adaptive" && p !== "openMeteo" && p !== "metno" && p !== "bbc")
            return "adaptive";
        return p;
    }

    /** Full weather refresh — current + daily forecast */
    function refreshNow(isAutoRetry) {
        _safetyTimer.stop();
        _retryTimer.stop();
        if (isAutoRetry !== true)
            _retryCount = 0;

        var r = weatherRoot;
        if (!r.hasSelectedTown) {
            r.loading = false;
            r.updateText = "";
            r.temperatureC = NaN;
            r.apparentC = NaN;
            r.windKmh = NaN;
            r.windDirection = NaN;
            r.pressureHpa = NaN;
            r.humidityPercent = NaN;
            r.uvIndex = NaN;
            r.snowDepthCm = NaN;
            r.pollenData = [];
            r.sunriseTimeText = "--";
            r.sunsetTimeText = "--";
            r.weatherCode = -1;
            r.isDay = -1;
            r.dailyData = [];
            r.hourlyData = [];
            return;
        }
        r.loading = true;
        r.uvIndex = NaN;
        r.snowDepthCm = NaN;
        r.pollenData = [];

        var provider = _providerId();
        var chain = (provider === "adaptive") ? ["openMeteo", "metno", "bbc"] : [provider];

        _fetchPollen();
        _activeIndex = -1;
        _tryProvider(chain, 0);
    }

    /** Hourly data fetch for a specific date string (yyyy-MM-dd) */
    function fetchHourlyForDate(dateStr) {
        var provider = _providerId();
        var ap = (provider === "adaptive") ? _updateProvider : provider;

        if (ap === "openMeteo") {
            _hourlyOpenMeteo(dateStr);
            return;
        }
        if (ap === "metno") {
            _hourlyMetNo(dateStr);
            return;
        }
        if (ap === "bbc") {
            _hourlyBbc(dateStr);
            return;
        }
        weatherRoot.hourlyData = [];
    }

    // ── Private: provider chain ───────────────────────────────────────────

    // _failed tracks which providers were attempted and returned errors.
    // Entries are added by each _current* function before calling _tryProvider(chain, idx+1).
    property var _failed: []

    // BBC Weather is keyed by a numeric location id resolved from lat/lon
    property string _bbcLocId: ""
    property string _bbcLocKey: ""

    // Index of the provider currently in flight — _tryProvider() calls that
    // arrive after a timeout-driven advance are stale and get ignored
    property int _activeIndex: -1
    property var _activeChain: null
    property string _updateProvider: "openMeteo"

    // A hung request must not leave the widget on "Loading…" forever:
    // after 20 s the chain moves on to the next provider
    property Timer _safetyTimer: Timer {
        interval: 20000
        repeat: false
        onTriggered: {
            if (weatherRoot && weatherRoot.loading && service._activeIndex >= 0) {
                console.warn("[WeatherService] provider timed out, advancing the chain");
                service._tryProvider(service._activeChain, service._activeIndex + 1);
            }
        }
    }

    // Bounded backoff after a total chain failure (offline, resume from
    // hibernation): 3 attempts, a real refreshNow() resets the counter
    property int _retryCount: 0
    readonly property var _retryDelays: [5000, 15000, 45000]
    property Timer _retryTimer: Timer {
        repeat: false
        onTriggered: service.refreshNow(true)
    }

    function _providerLabel(p) {
        if (p === "metno")
            return "met.no";
        if (p === "bbc")
            return "BBC Weather";
        return "Open-Meteo";
    }

    function _tryProvider(chain, idx) {
        if (idx <= _activeIndex)
            return;
        _activeIndex = idx;
        _activeChain = chain;
        if (idx >= chain.length) {
            weatherRoot.loading = false;
            // Show exactly which provider(s) failed instead of a generic message
            var names = chain.map(function (p) {
                return _providerLabel(p);
            });
            if (_retryCount < _retryDelays.length) {
                _retryTimer.interval = _retryDelays[_retryCount];
                _retryCount++;
                _retryTimer.restart();
                weatherRoot.updateText = i18n("Failed: %1 — retrying…", names.join(", "));
            } else {
                weatherRoot.updateText = i18n("Failed: %1", names.join(", "));
            }
            _failed = [];
            return;
        }
        var p = chain[idx];
        _updateProvider = p;
        _safetyTimer.restart();
        if (p === "metno") {
            _currentMetNo(chain, idx);
            return;
        }
        if (p === "bbc") {
            _currentBbc(chain, idx);
            return;
        }
        _currentOpenMeteo(chain, idx); // default
    }

    // ─── Open-Meteo ───────────────────────────────────────────────────────

    function _currentOpenMeteo(chain, idx) {
        var r = weatherRoot;
        var tz = (Plasmoid.configuration.timezone || "").trim();
        var url = "https://api.open-meteo.com/v1/forecast" + "?latitude=" + Plasmoid.configuration.latitude + "&longitude=" + Plasmoid.configuration.longitude + "&timezone=" + encodeURIComponent(tz.length > 0 ? tz : "auto") + "&current=temperature_2m,apparent_temperature,relative_humidity_2m," + "weather_code,wind_speed_10m,wind_direction_10m,surface_pressure," + "uv_index,snow_depth,is_day" + "&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset";

        var req = new XMLHttpRequest();
        req.open("GET", url);
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200) {
                _tryProvider(chain, idx + 1);
                return;
            }
            var d = JSON.parse(req.responseText);
            if (!d.current) {
                _tryProvider(chain, idx + 1);
                return;
            }
            var c = d.current;
            if (idx !== _activeIndex)
                return;
            r.temperatureC = c.temperature_2m;
            r.apparentC = c.apparent_temperature;
            r.humidityPercent = c.relative_humidity_2m;
            r.windKmh = c.wind_speed_10m;
            r.windDirection = isNaN(c.wind_direction_10m) ? NaN : c.wind_direction_10m;
            r.pressureHpa = c.surface_pressure;
            r.uvIndex = (c.uv_index !== undefined && c.uv_index !== null) ? c.uv_index : NaN;
            r.snowDepthCm = (c.snow_depth !== undefined && c.snow_depth !== null) ? c.snow_depth * 100 : NaN;
            r.weatherCode = c.weather_code;
            r.isDay = (c.is_day !== undefined) ? c.is_day : -1;
            r.sunriseTimeText = (d.daily && d.daily.sunrise && d.daily.sunrise.length > 0) ? Qt.formatTime(new Date(d.daily.sunrise[0]), "HH:mm") : "--";
            r.sunsetTimeText = (d.daily && d.daily.sunset && d.daily.sunset.length > 0) ? Qt.formatTime(new Date(d.daily.sunset[0]), "HH:mm") : "--";
            var nd = [];
            if (d.daily && d.daily.time) {
                var maxD = Math.min(Plasmoid.configuration.forecastDays, d.daily.time.length);
                for (var i = 0; i < maxD; ++i)
                    nd.push({
                        day: Qt.formatDate(new Date(d.daily.time[i]), "ddd"),
                        dateStr: d.daily.time[i],
                        maxC: d.daily.temperature_2m_max[i],
                        minC: d.daily.temperature_2m_min[i],
                        code: d.daily.weather_code[i]
                    });
            }
            r.dailyData = nd;
            r.loading = false;
            r.updateText = i18n("Updated %1 (Open-Meteo)", Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat)));
        };
        req.send();
    }

    // ─── met.no ───────────────────────────────────────────────────────────

    function _currentMetNo(chain, idx) {
        var r = weatherRoot;
        var alt = Plasmoid.configuration.altitude;
        var url = "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=" + encodeURIComponent(Plasmoid.configuration.latitude) + "&lon=" + encodeURIComponent(Plasmoid.configuration.longitude) + ((!isNaN(alt) && alt !== 0) ? "&altitude=" + Math.round(alt) : "");

        var req = new XMLHttpRequest();
        req.open("GET", url);
        // met.no Terms of Service: User-Agent identifying the app is MANDATORY.
        // Requests without it receive 403 Forbidden.
        req.setRequestHeader("User-Agent", "AdvancedWeatherWidget/1.0 github.com/pnedyalkov91/advanced-weather-widget");
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200) {
                _tryProvider(chain, idx + 1);
                return;
            }
            var d = JSON.parse(req.responseText);
            if (!d.properties || !d.properties.timeseries || d.properties.timeseries.length === 0) {
                _tryProvider(chain, idx + 1);
                return;
            }
            var ts = d.properties.timeseries[0];
            var det = (ts.data && ts.data.instant) ? ts.data.instant.details : null;
            if (!det) {
                _tryProvider(chain, idx + 1);
                return;
            }

            if (idx !== _activeIndex)
                return;
            r.temperatureC = det.air_temperature;
            r.apparentC = det.air_temperature;
            r.humidityPercent = det.relative_humidity;
            r.pressureHpa = det.air_pressure_at_sea_level;
            r.windKmh = (det.wind_speed !== undefined) ? det.wind_speed * 3.6 : NaN;
            r.windDirection = (det.wind_from_direction !== undefined) ? det.wind_from_direction : NaN;
            var sym = (ts.data && ts.data.next_1_hours && ts.data.next_1_hours.summary) ? ts.data.next_1_hours.summary.symbol_code : "";
            r.weatherCode = W.metNoSymbolToWmo(sym);
            r.isDay = -1;   // met.no provides no is_day; derive from sunrise/sunset
            // met.no does not provide sunrise/sunset — fetch from Open-Meteo as fallback.
            r.sunriseTimeText = "--";
            r.sunsetTimeText = "--";
            _fetchSunTimesOpenMeteo();

            // Build daily forecast from timeseries
            var seen = {};
            d.properties.timeseries.forEach(function (t2) {
                var dd = new Date(t2.time);
                var dk = Qt.formatDate(dd, "yyyy-MM-dd");
                var hr = dd.getHours();
                var det2 = (t2.data && t2.data.instant) ? t2.data.instant.details : null;
                if (!det2)
                    return;
                if (!seen[dk] || Math.abs(hr - 12) < Math.abs(seen[dk].hour - 12)) {
                    var s2 = (t2.data && t2.data.next_1_hours && t2.data.next_1_hours.summary) ? t2.data.next_1_hours.summary.symbol_code : "";
                    seen[dk] = {
                        hour: hr,
                        tempC: det2.air_temperature,
                        code: W.metNoSymbolToWmo(s2),
                        dk: dk
                    };
                }
            });
            var nd = [];
            Object.keys(seen).sort().forEach(function (k) {
                if (nd.length >= Plasmoid.configuration.forecastDays)
                    return;
                var s3 = seen[k];
                nd.push({
                    day: Qt.formatDate(new Date(k), "ddd"),
                    dateStr: k,
                    maxC: s3.tempC,
                    minC: s3.tempC,
                    code: s3.code
                });
            });
            r.dailyData = nd;
            r.loading = false;
            r.updateText = i18n("Updated %1 (met.no)", Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat)));
        };
        req.send();
    }

    // ─── BBC Weather ─────────────────────────────────────────────────────────

    function _resolveBbcId(cb) {
        var lat = Plasmoid.configuration.latitude;
        var lon = Plasmoid.configuration.longitude;
        var key = Number(lat).toFixed(3) + "," + Number(lon).toFixed(3);
        if (_bbcLocKey === key && _bbcLocId) {
            cb(_bbcLocId);
            return;
        }
        var url = "https://locator-service.api.bbci.co.uk/locations"
            + "?api_key=AGbFAKx58hyjQScCXIYrxuEwJh2W2cmv"
            + "&stack=aws&locale=en&filter=international"
            + "&place-types=settlement%2Cairport%2Cdistrict&order=importance"
            + "&latitude=" + encodeURIComponent(lat)
            + "&longitude=" + encodeURIComponent(lon)
            + "&format=json";
        var req = new XMLHttpRequest();
        req.open("GET", url);
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200) {
                cb(null);
                return;
            }
            try {
                var d = JSON.parse(req.responseText);
                var results = d && d.response && d.response.results ? d.response.results.results : null;
                if (!results || results.length === 0) {
                    cb(null);
                    return;
                }
                _bbcLocKey = key;
                _bbcLocId = results[0].id;
                cb(results[0].id);
            } catch (e) {
                cb(null);
            }
        };
        req.send();
    }

    function _currentBbc(chain, idx) {
        var r = weatherRoot;
        _resolveBbcId(function (id) {
            if (!id) {
                _tryProvider(chain, idx + 1);
                return;
            }
            var req = new XMLHttpRequest();
            req.open("GET", "https://weather-broker-cdn.api.bbci.co.uk/en/forecast/aggregated/" + encodeURIComponent(id));
            req.onreadystatechange = function () {
                if (req.readyState !== XMLHttpRequest.DONE)
                    return;
                if (req.status !== 200) {
                    _tryProvider(chain, idx + 1);
                    return;
                }
                var d;
                try {
                    d = JSON.parse(req.responseText);
                } catch (e) {
                    _tryProvider(chain, idx + 1);
                    return;
                }
                var fcs = d.forecasts;
                if (!fcs || fcs.length === 0) {
                    _tryProvider(chain, idx + 1);
                    return;
                }
                var today = fcs[0];
                var sum0 = today.summary ? today.summary.report : null;
                var cur = (today.detailed && today.detailed.reports && today.detailed.reports.length > 0) ? today.detailed.reports[0] : sum0;
                if (!cur) {
                    _tryProvider(chain, idx + 1);
                    return;
                }
                if (idx !== _activeIndex)
                    return;
                r.temperatureC = (cur.temperatureC !== undefined && cur.temperatureC !== null) ? cur.temperatureC : cur.maxTempC;
                r.apparentC = (cur.feelsLikeTemperatureC !== undefined && cur.feelsLikeTemperatureC !== null) ? cur.feelsLikeTemperatureC : NaN;
                r.humidityPercent = (cur.humidity !== undefined) ? cur.humidity : NaN;
                r.pressureHpa = (cur.pressure !== undefined) ? cur.pressure : NaN;
                r.windKmh = (cur.windSpeedKph !== undefined) ? cur.windSpeedKph : NaN;
                r.windDirection = W.compassToDegrees(cur.windDirection);
                r.weatherCode = W.bbcWeatherTypeToWmo(cur.weatherType);
                r.isDay = W.bbcWeatherTypeIsDay(cur.weatherType);
                r.sunriseTimeText = (sum0 && sum0.sunrise) ? sum0.sunrise : "--";
                r.sunsetTimeText = (sum0 && sum0.sunset) ? sum0.sunset : "--";
                var nd = [];
                var maxD = Math.min(Plasmoid.configuration.forecastDays, fcs.length);
                for (var i = 0; i < maxD; ++i) {
                    var day = fcs[i].summary ? fcs[i].summary.report : null;
                    if (!day)
                        continue;
                    nd.push({
                        day: Qt.formatDate(new Date(day.localDate), "ddd"),
                        dateStr: day.localDate,
                        maxC: (day.maxTempC !== undefined && day.maxTempC !== null) ? day.maxTempC : NaN,
                        minC: (day.minTempC !== undefined && day.minTempC !== null) ? day.minTempC : NaN,
                        code: W.bbcWeatherTypeToWmo(day.weatherType)
                    });
                }
                r.dailyData = nd;
                r.loading = false;
                r.updateText = i18n("Updated %1 (BBC Weather)", Qt.formatTime(new Date(), Qt.locale().timeFormat(Locale.ShortFormat)));
            };
            req.send();
        });
    }

    // ─── Pollen (Open-Meteo air quality) ────────────────────────────────────

    function _fetchPollen() {
        var r = weatherRoot;
        var tz = (Plasmoid.configuration.timezone || "").trim();
        var url = "https://air-quality-api.open-meteo.com/v1/air-quality"
            + "?latitude=" + Plasmoid.configuration.latitude
            + "&longitude=" + Plasmoid.configuration.longitude
            + "&current=alder_pollen,birch_pollen,grass_pollen,mugwort_pollen,olive_pollen,ragweed_pollen"
            + "&timezone=" + encodeURIComponent(tz.length > 0 ? tz : "auto");
        var req = new XMLHttpRequest();
        req.open("GET", url);
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200)
                return;
            try {
                var d = JSON.parse(req.responseText);
                var c = d.current || {};
                var keys = [
                    { key: "alder", field: "alder_pollen" },
                    { key: "birch", field: "birch_pollen" },
                    { key: "grass", field: "grass_pollen" },
                    { key: "mugwort", field: "mugwort_pollen" },
                    { key: "olive", field: "olive_pollen" },
                    { key: "ragweed", field: "ragweed_pollen" }
                ];
                var pd = [];
                keys.forEach(function (k) {
                    var v = c[k.field];
                    pd.push({ key: k.key, value: (v !== undefined && v !== null) ? v : NaN });
                });
                r.pollenData = pd;
            } catch (e) {}
        };
        req.send();
    }

    // ─── Sunrise/sunset fallback for providers that don't supply it ─────────

    /**
     * Fetches today's sunrise and sunset from Open-Meteo and writes them
     * into weatherRoot.  Called after met.no succeeds so night-icon logic
     * and isNightTime() work correctly even without a primary API for these.
     */
    function _fetchSunTimesOpenMeteo() {
        var r = weatherRoot;
        var tz = (Plasmoid.configuration.timezone || "").trim();
        var today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        var url = "https://api.open-meteo.com/v1/forecast"
            + "?latitude="  + Plasmoid.configuration.latitude
            + "&longitude=" + Plasmoid.configuration.longitude
            + "&timezone="  + encodeURIComponent(tz.length > 0 ? tz : "auto")
            + "&daily=sunrise,sunset"
            + "&start_date=" + today
            + "&end_date="   + today;
        var req = new XMLHttpRequest();
        req.open("GET", url);
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200)
                return;  // leave "--" in place — better than crashing
            try {
                var d = JSON.parse(req.responseText);
                if (d.daily && d.daily.sunrise && d.daily.sunrise.length > 0)
                    r.sunriseTimeText = Qt.formatTime(new Date(d.daily.sunrise[0]), "HH:mm");
                if (d.daily && d.daily.sunset && d.daily.sunset.length > 0)
                    r.sunsetTimeText = Qt.formatTime(new Date(d.daily.sunset[0]), "HH:mm");
            } catch (e) {}
        };
        req.send();
    }

    // ─── Hourly fetchers ──────────────────────────────────────────────────

    function _hourlyOpenMeteo(dateStr) {
        var r = weatherRoot;
        var tz = (Plasmoid.configuration.timezone || "").trim();
        var url = "https://api.open-meteo.com/v1/forecast?latitude=" + Plasmoid.configuration.latitude + "&longitude=" + Plasmoid.configuration.longitude + "&timezone=" + encodeURIComponent(tz.length > 0 ? tz : "auto") + "&hourly=temperature_2m,weather_code,wind_speed_10m,wind_direction_10m,relative_humidity_2m,precipitation_probability" + "&start_date=" + dateStr + "&end_date=" + dateStr;
        var req = new XMLHttpRequest();
        req.open("GET", url);
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200) {
                r.hourlyData = [];
                return;
            }
            var d = JSON.parse(req.responseText);
            var arr = [];
            if (d.hourly && d.hourly.time)
                for (var i = 0; i < d.hourly.time.length; ++i)
                    arr.push({
                        hour: Qt.formatTime(new Date(d.hourly.time[i]), "HH:mm"),
                        tempC: d.hourly.temperature_2m[i],
                        code: d.hourly.weather_code[i],
                        windKmh: d.hourly.wind_speed_10m[i],
                        windDeg: d.hourly.wind_direction_10m ? d.hourly.wind_direction_10m[i] : NaN,
                        humidity: d.hourly.relative_humidity_2m[i],
                        precipProb: d.hourly.precipitation_probability ? d.hourly.precipitation_probability[i] : NaN
                    });
            r.hourlyData = arr;
        };
        req.send();
    }

    function _bbcSlotTime(rep) {
        return (rep.timeslot && rep.timeslot.length >= 5) ? rep.timeslot.substr(0, 5) : "--";
    }

    function _bbcHourEntry(rep) {
        return {
            hour: _bbcSlotTime(rep),
            tempC: (rep.temperatureC !== undefined) ? rep.temperatureC : NaN,
            code: W.bbcWeatherTypeToWmo(rep.weatherType),
            windKmh: (rep.windSpeedKph !== undefined) ? rep.windSpeedKph : NaN,
            windDeg: W.compassToDegrees(rep.windDirection),
            humidity: (rep.humidity !== undefined) ? rep.humidity : NaN,
            precipProb: (rep.precipitationProbabilityInPercent !== undefined) ? rep.precipitationProbabilityInPercent : NaN
        };
    }

    function _bbcHourlyFrom(d, dateStr) {
        var arr = [];
        var nextDate = new Date(dateStr + "T00:00:00");
        nextDate.setDate(nextDate.getDate() + 1);
        var nextDateStr = Qt.formatDate(nextDate, "yyyy-MM-dd");
        var nextRep = null;
        if (d.forecasts)
            d.forecasts.forEach(function (fc) {
                var reps = (fc.detailed && fc.detailed.reports) ? fc.detailed.reports : [];
                reps.forEach(function (rep) {
                    if (rep.localDate === dateStr) {
                        arr.push(_bbcHourEntry(rep));
                    } else if (rep.localDate === nextDateStr) {
                        if (!nextRep || _bbcSlotTime(rep) < _bbcSlotTime(nextRep))
                            nextRep = rep;
                    }
                });
            });
        if (nextRep)
            arr.push(_bbcHourEntry(nextRep));
        return arr;
    }

    function _hourlyBbc(dateStr) {
        var r = weatherRoot;
        _resolveBbcId(function (id) {
            if (!id) {
                r.hourlyData = [];
                return;
            }
            var req = new XMLHttpRequest();
            req.open("GET", "https://weather-broker-cdn.api.bbci.co.uk/en/forecast/aggregated/" + encodeURIComponent(id));
            req.onreadystatechange = function () {
                if (req.readyState !== XMLHttpRequest.DONE)
                    return;
                if (req.status !== 200) {
                    r.hourlyData = [];
                    return;
                }
                try {
                    r.hourlyData = _bbcHourlyFrom(JSON.parse(req.responseText), dateStr);
                } catch (e) {
                    r.hourlyData = [];
                }
            };
            req.send();
        });
    }

    function _hourlyMetNo(dateStr) {
        var r = weatherRoot;
        var alt = Plasmoid.configuration.altitude;
        var url = "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=" + encodeURIComponent(Plasmoid.configuration.latitude) + "&lon=" + encodeURIComponent(Plasmoid.configuration.longitude) + ((!isNaN(alt) && alt !== 0) ? "&altitude=" + Math.round(alt) : "");
        var req = new XMLHttpRequest();
        req.open("GET", url);
        req.setRequestHeader("User-Agent", "AdvancedWeatherWidget/1.0 github.com/pnedyalkov91/advanced-weather-widget");
        req.onreadystatechange = function () {
            if (req.readyState !== XMLHttpRequest.DONE)
                return;
            if (req.status !== 200) {
                r.hourlyData = [];
                return;
            }
            var d = JSON.parse(req.responseText);
            var arr = [];
            if (d.properties && d.properties.timeseries)
                d.properties.timeseries.forEach(function (ts) {
                    var dd = new Date(ts.time);
                    if (Qt.formatDate(dd, "yyyy-MM-dd") === dateStr) {
                        var det = (ts.data && ts.data.instant) ? ts.data.instant.details : null;
                        if (!det)
                            return;
                        var sym = (ts.data && ts.data.next_1_hours && ts.data.next_1_hours.summary) ? ts.data.next_1_hours.summary.symbol_code : "";
                        arr.push({
                            hour: Qt.formatTime(dd, "HH:mm"),
                            tempC: det.air_temperature,
                            code: W.metNoSymbolToWmo(sym),
                            windKmh: det.wind_speed !== undefined ? det.wind_speed * 3.6 : NaN,
                            windDeg: det.wind_from_direction !== undefined ? det.wind_from_direction : NaN,
                            humidity: det.relative_humidity,
                            precipProb: (ts.data && ts.data.next_1_hours && ts.data.next_1_hours.details && ts.data.next_1_hours.details.probability_of_precipitation !== undefined) ? ts.data.next_1_hours.details.probability_of_precipitation : NaN
                        });
                    }
                });
            r.hourlyData = arr;
        };
        req.send();
    }
}
