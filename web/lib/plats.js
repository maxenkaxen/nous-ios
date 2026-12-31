// Vissa frågor går inte att svara på utan att veta var man är. Bara då hämtas orten, och bara om man har sagt ja till det i telefonen.
// Vilken ort som helst i frågan räcker: "vädret i Oslo" behöver inte veta var telefonen är.
const word = list => new RegExp(`(?<![\\p{L}])(?:${list})(?![\\p{L}])`, 'iu')
const NEAR = word('nära mig|i närheten|häromkring|här omkring|här i (?:krokarna|stan|byn|trakten)|där jag är|var är jag|närmaste|härifrån|här ute|på orten')
const SKY = word('väder|vädret|väderprognos(?:en)?|prognosen|regnar?|snöar?|åskar?|blåsa|blåser|soligt|molnigt|solnedgång(?:en)?|soluppgång(?:en)?|går solen (?:ner|upp)|(?:hur )?(?:varmt|kallt|många grader)(?: är det| blir det)?(?: ute| i dag| idag| i morgon| imorgon| i kväll)|paraply(?:et)?|behöver jag (?:jacka|regnkläder)')
const NAMED = /(?<![\p{L}])(?:i|på|till|från|runt|nära|kring|över|utanför) (?:norra |södra |västra |östra |centrala )?\p{Lu}[\p{L}-]+/u
export const wantsPlace = text => (NEAR.test(text) || SKY.test(text)) && !NAMED.test(text)
