.pragma library

// Calculs du tableau de bord. Pur JS (pas de QML) pour pouvoir le tester avec node.

const MG_PER_CUP = 80   // estimation : un expresso / café filtre moyen
const WEEKDAYS = ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]
const MONTHS = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

function dayKey(d) {
    return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0")
}
function parseKey(k) {
    const p = k.split("-").map(Number)
    return new Date(p[0], p[1] - 1, p[2])
}
function addDays(d, n) {   // passe les changements d'heure sans souci
    const r = new Date(d.getFullYear(), d.getMonth(), d.getDate())
    r.setDate(r.getDate() + n)
    return r
}
function mondayIndex(d) { return (d.getDay() + 6) % 7 }   // 0 = lundi
function shortDate(d) { return d.getDate() + " " + MONTHS[d.getMonth()] }
function hhmm(minutes) {
    const m = Math.round(minutes)
    return Math.floor(m / 60) + "h" + String(m % 60).padStart(2, "0")
}
function toMinutes(s) {
    const p = String(s).split(":").map(Number)
    return p[0] * 60 + (p[1] || 0)
}
function sum(a) { return a.reduce((x, y) => x + y, 0) }
function round1(x) { return Math.round(x * 10) / 10 }
function pctChange(now, before) {
    if (before === 0) return now === 0 ? 0 : null   // null = pas de base de comparaison
    return Math.round((now - before) / before * 100)
}

// Autres boissons (Monster, Red Bull…) saisies en mg de caféine :
// { "AAAA-MM-JJ": [{ t: "HH:MM", mg: 160, n: "Monster", after: <cafés déjà comptés> }] }
function mgPerCup() { return MG_PER_CUP }
function mgToCups(mg) { return round1((Number(mg) || 0) / MG_PER_CUP) }
function drinksMg(list) { return sum((list || []).map(d => Number(d.mg) || 0)) }

// Cafés + boissons converties en équivalent café, jour par jour
function merge(history, drinks) {
    const out = {}
    Object.keys(history || {}).forEach(k => out[k] = Number(history[k]) || 0)
    Object.keys(drinks || {}).forEach(k => {
        const mg = drinksMg(drinks[k])
        if (mg > 0) out[k] = round1((out[k] || 0) + mg / MG_PER_CUP)
    })
    return out
}

function compute(cupsHistory, times, limit, now, drinks) {
    now = now || new Date()
    drinks = drinks || {}
    const history = merge(cupsHistory, drinks)
    const mgOf = k => (Number((cupsHistory || {})[k]) || 0) * MG_PER_CUP + drinksMg(drinks[k])
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate())
    const keys = Object.keys(history || {}).filter(k => /^\d{4}-\d{2}-\d{2}$/.test(k)).sort()
    if (keys.length === 0) {   // même forme que d'habitude, tout à 0
        const blank = {}
        blank[dayKey(today)] = 0
        return Object.assign(compute(blank, {}, limit, now), { empty: true })
    }

    // Tous les jours depuis le premier jour enregistré (les jours absents comptent pour 0)
    const first = parseKey(keys[0])
    const days = []
    for (let d = first; d <= today; d = addDays(d, 1)) {
        const k = dayKey(d)
        days.push({ key: k, date: d, value: history[k] || 0 })
    }
    const byKey = {}
    days.forEach(d => byKey[d.key] = d.value)
    const val = d => byKey[dayKey(d)] || 0

    const tracked = days.length
    const total = round1(sum(days.map(d => d.value)))
    const totalMg = sum(days.map(d => mgOf(d.key)))
    const active = days.filter(d => d.value > 0)
    const activeDays = active.length
    const avgActive = activeDays ? total / activeDays : 0
    const avgAll = total / tracked
    const avgWeek = avgAll * 7

    // Record
    let rec = days[0]
    days.forEach(d => { if (d.value > rec.value) rec = d })

    // Dépassements & séries
    const overDays = days.filter(d => d.value > limit).length
    let bestOk = 0, run = 0
    days.forEach(d => { run = d.value <= limit ? run + 1 : 0; bestOk = Math.max(bestOk, run) })
    const currentOk = run
    let coffeeStreak = 0
    {
        let i = days.length - 1
        if (i >= 0 && days[i].value === 0) i--          // aujourd'hui pas encore commencé : on part d'hier
        while (i >= 0 && days[i].value > 0) { coffeeStreak++; i-- }
    }
    let bestCoffeeStreak = 0
    run = 0
    days.forEach(d => { run = d.value > 0 ? run + 1 : 0; bestCoffeeStreak = Math.max(bestCoffeeStreak, run) })

    // Répartition du nombre de cafés par jour (jours avec café, arrondi au café près)
    const bucket = v => Math.max(1, Math.round(v))
    const distMax = Math.max(1, Math.round(rec.value))
    const distribution = []
    for (let n = 1; n <= distMax; n++) distribution.push({ cups: n, days: active.filter(d => bucket(d.value) === n).length })

    // Par jour de la semaine
    const wdSum = [0, 0, 0, 0, 0, 0, 0], wdAll = [0, 0, 0, 0, 0, 0, 0], wdActive = [0, 0, 0, 0, 0, 0, 0]
    days.forEach(d => {
        const i = mondayIndex(d.date)
        wdSum[i] += d.value; wdAll[i]++
        if (d.value > 0) wdActive[i]++
    })
    const weekdays = WEEKDAYS.map((label, i) => ({
        label: label,
        avg: wdActive[i] ? wdSum[i] / wdActive[i] : 0,   // moyenne sans les jours à 0
        avgAll: wdAll[i] ? wdSum[i] / wdAll[i] : 0,
        total: wdSum[i]
    }))
    let favIdx = -1
    weekdays.forEach((w, i) => { if (w.total > 0 && (favIdx < 0 || w.avgAll > weekdays[favIdx].avgAll)) favIdx = i })

    // Tendances
    const windowSum = (from, n) => { let s = 0; for (let i = 0; i < n; i++) s += val(addDays(from, i)); return round1(s) }
    const last7 = windowSum(addDays(today, -6), 7)
    const prev7 = windowSum(addDays(today, -13), 7)
    const weekStart = addDays(today, -mondayIndex(today))
    const thisWeek = windowSum(weekStart, mondayIndex(today) + 1)
    const lastWeek = windowSum(addDays(weekStart, -7), 7)
    const monthStart = new Date(today.getFullYear(), today.getMonth(), 1)
    const prevMonthStart = new Date(today.getFullYear(), today.getMonth() - 1, 1)
    const thisMonth = windowSum(monthStart, today.getDate())
    const lastMonth = windowSum(prevMonthStart, Math.round((monthStart - prevMonthStart) / 86400000))

    // 30 derniers jours
    const last30 = []
    for (let i = 29; i >= 0; i--) {
        const d = addDays(today, -i)
        last30.push({ key: dayKey(d), label: shortDate(d), weekday: WEEKDAYS[mondayIndex(d)], value: val(d),
                      tracked: d >= first, isToday: i === 0 })
    }

    // Calendrier : 18 semaines, colonnes = semaines (lundi en haut)
    const HEAT_WEEKS = 18
    const heatStart = addDays(weekStart, -7 * (HEAT_WEEKS - 1))
    const heatmap = []
    for (let w = 0; w < HEAT_WEEKS; w++) {
        const col = []
        for (let r = 0; r < 7; r++) {
            const d = addDays(heatStart, w * 7 + r)
            col.push({ label: WEEKDAYS[r] + " " + shortDate(d), value: val(d),
                       state: d > today ? "future" : d < first ? "untracked" : "tracked" })
        }
        heatmap.push({ month: (w === 0 || addDays(heatStart, w * 7).getDate() <= 7) ? MONTHS[addDays(heatStart, w * 7).getMonth()] : "",
                       days: col })
    }

    // Horaires (enregistrés depuis l'ajout du tableau de bord). Une boisson pèse son équivalent café.
    const hours = new Array(24).fill(0)
    const firsts = [], lasts = []
    let timedCups = 0
    const perDay = {}
    const push = (k, s, w) => { const m = toMinutes(s); if (!isNaN(m)) (perDay[k] = perDay[k] || []).push({ m: m, w: w }) }
    Object.keys(times || {}).forEach(k => (times[k] || []).forEach(s => push(k, s, 1)))
    Object.keys(drinks).forEach(k => (drinks[k] || []).forEach(d => push(k, d.t, (Number(d.mg) || 0) / MG_PER_CUP)))
    Object.keys(perDay).forEach(k => {
        const list = perDay[k].sort((a, b) => a.m - b.m)
        list.forEach(e => { hours[Math.floor(e.m / 60) % 24] += e.w; timedCups += e.w })
        firsts.push(list[0].m); lasts.push(list[list.length - 1].m)
    })
    let peakHour = -1
    hours.forEach((n, h) => { if (n > 0 && (peakHour < 0 || n > hours[peakHour])) peakHour = h })
    const avg = a => sum(a) / a.length

    return {
        empty: false,
        limit: limit,
        sinceLabel: shortDate(first) + " " + first.getFullYear(),
        tracked: tracked,
        total: total,
        activeDays: activeDays,
        zeroDays: tracked - activeDays,
        avgActive: avgActive,
        avgAll: avgAll,
        avgWeek: avgWeek,
        record: rec.value,
        recordLabel: rec.value ? shortDate(rec.date) + " " + rec.date.getFullYear() : "—",
        overDays: overDays,
        overPct: Math.round(overDays / tracked * 100),
        currentOk: currentOk,
        bestOk: bestOk,
        coffeeStreak: coffeeStreak,
        bestCoffeeStreak: bestCoffeeStreak,
        distribution: distribution,
        weekdays: weekdays,
        favouriteDay: favIdx >= 0 ? ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche"][favIdx] : "—",
        last7: last7, prev7: prev7, trend7: pctChange(last7, prev7),
        thisWeek: thisWeek, lastWeek: lastWeek,
        thisMonth: thisMonth, lastMonth: lastMonth,
        last30: last30,
        heatmap: heatmap,
        caffeineTotalG: totalMg / 1000,
        caffeineAvgMg: activeDays ? Math.round(totalMg / activeDays) : 0,
        caffeineTodayMg: Math.round(mgOf(dayKey(today))),
        mgPerCup: MG_PER_CUP,
        timedCups: round1(timedCups),
        hours: hours.map(round1),
        firstCup: firsts.length ? hhmm(avg(firsts)) : "—",
        lastCup: lasts.length ? hhmm(avg(lasts)) : "—",
        earliest: firsts.length ? hhmm(Math.min.apply(null, firsts)) : "—",
        latest: lasts.length ? hhmm(Math.max.apply(null, lasts)) : "—",
        peakHour: peakHour >= 0 ? peakHour + "h–" + (peakHour + 1) + "h" : "—"
    }
}
