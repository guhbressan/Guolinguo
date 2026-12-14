import 'package:guolinguo/features/practice/domain/app_language.dart';

// Two sample words per approximate frequency band; estimates are indicative only.
const placementWords = <AppLanguage, List<String>>{
  AppLanguage.english: [
    'house',
    'water',
    'travel',
    'garden',
    'borrow',
    'village',
    'whisper',
    'harvest',
    'plausible',
    'reluctant'
  ],
  AppLanguage.portuguese: [
    'casa',
    'água',
    'viagem',
    'jardim',
    'emprestar',
    'aldeia',
    'sussurro',
    'colheita',
    'plausível',
    'relutante'
  ],
  AppLanguage.spanish: [
    'casa',
    'agua',
    'viaje',
    'jardín',
    'prestar',
    'aldea',
    'susurro',
    'cosecha',
    'plausible',
    'reacio'
  ],
  AppLanguage.french: [
    'maison',
    'eau',
    'voyage',
    'jardin',
    'prêter',
    'village',
    'murmure',
    'récolte',
    'vraisemblable',
    'réticent'
  ],
  AppLanguage.italian: [
    'casa',
    'acqua',
    'viaggio',
    'giardino',
    'prestare',
    'villaggio',
    'sussurro',
    'raccolto',
    'plausibile',
    'riluttante'
  ],
  AppLanguage.german: [
    'Haus',
    'Wasser',
    'Reise',
    'Garten',
    'leihen',
    'Dorf',
    'Flüstern',
    'Ernte',
    'plausibel',
    'widerwillig'
  ],
  AppLanguage.japanese: [
    '家',
    '水',
    '旅行',
    '庭',
    '借りる',
    '村',
    'ささやき',
    '収穫',
    'もっともらしい',
    '気乗りしない'
  ],
  AppLanguage.mandarin: [
    '家',
    '水',
    '旅行',
    '花园',
    '借',
    '村庄',
    '耳语',
    '收获',
    '合理',
    '不情愿'
  ],
  AppLanguage.korean: [
    '집',
    '물',
    '여행',
    '정원',
    '빌리다',
    '마을',
    '속삭임',
    '수확',
    '그럴듯한',
    '마지못한'
  ],
  AppLanguage.arabic: [
    'بيت',
    'ماء',
    'سفر',
    'حديقة',
    'يستعير',
    'قرية',
    'همس',
    'حصاد',
    'معقول',
    'متردد'
  ],
};
const placementSentences = <AppLanguage, List<String>>{
  AppLanguage.english: [
    'I like this place.',
    'We are going to the market tomorrow.',
    'Although it was raining, we decided to continue our journey.'
  ],
  AppLanguage.portuguese: [
    'Eu gosto deste lugar.',
    'Vamos ao mercado amanhã.',
    'Embora estivesse chovendo, decidimos continuar nossa viagem.'
  ],
  AppLanguage.spanish: [
    'Me gusta este lugar.',
    'Mañana vamos al mercado.',
    'Aunque llovía, decidimos continuar nuestro viaje.'
  ],
  AppLanguage.french: [
    "J’aime cet endroit.",
    'Nous allons au marché demain.',
    'Bien que la pluie tombait, nous avons décidé de continuer notre voyage.'
  ],
  AppLanguage.italian: [
    'Mi piace questo posto.',
    'Domani andiamo al mercato.',
    'Anche se pioveva, abbiamo deciso di continuare il nostro viaggio.'
  ],
  AppLanguage.german: [
    'Ich mag diesen Ort.',
    'Morgen gehen wir zum Markt.',
    'Obwohl es regnete, beschlossen wir, unsere Reise fortzusetzen.'
  ],
  AppLanguage.japanese: [
    '私はここが好きです。',
    '明日は市場に行きます。',
    '雨が降っていましたが、私たちは旅を続けることにしました。'
  ],
  AppLanguage.mandarin: ['我喜欢这个地方。', '我们明天去市场。', '虽然下着雨，我们还是决定继续旅行。'],
  AppLanguage.korean: [
    '저는 이곳이 좋아요.',
    '우리는 내일 시장에 갑니다.',
    '비가 왔지만 우리는 여행을 계속하기로 했습니다.'
  ],
  AppLanguage.arabic: [
    'أنا أحب هذا المكان.',
    'سنذهب إلى السوق غداً.',
    'على الرغم من المطر، قررنا مواصلة رحلتنا.'
  ],
};
