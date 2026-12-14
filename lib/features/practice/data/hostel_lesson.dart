import 'package:guolinguo/features/practice/domain/exercise.dart';
import 'package:guolinguo/features/practice/domain/lesson.dart';

const List<Exercise> hostelFluencyLesson = <Exercise>[
  Exercise(
    id: 'hostel-01',
    text: 'So, what brings you to this part of the world?',
    translation: 'Então, o que trouxe você para esta parte do mundo?',
    phonetic: '/soʊ, wʌt brɪŋz ju tə ðɪs pɑrt əv ðə wɜrld?/',
    context: 'Conhecendo alguém',
    focus: 'Conecte “brings you” e reduza o som de “to”.',
    expectedDuration: Duration(milliseconds: 3300),
  ),
  Exercise(
    id: 'hostel-02',
    text: "I've been traveling on and off for the past few months.",
    translation: 'Tenho viajado de forma intermitente nos últimos meses.',
    phonetic: '/aɪv bɪn ˈtrævəlɪŋ ɑn ən ɔf fər ðə pæst fju mʌnθs/',
    context: 'Falando da viagem',
    focus: 'Mantenha “on and off” como um único bloco rítmico.',
    expectedDuration: Duration(milliseconds: 3600),
  ),
  Exercise(
    id: 'hostel-03',
    text: "If you're up for it, a few of us are grabbing a drink later.",
    translation: 'Se você animar, alguns de nós vamos tomar algo mais tarde.',
    phonetic: '/ɪf jʊr ʌp fər ɪt, ə fju əv ʌs ər ˈɡræbɪŋ ə drɪŋk ˈleɪtər/',
    context: 'Fazendo um convite',
    focus: 'Dê ênfase a “up for it”, “drink” e “later”.',
    expectedDuration: Duration(milliseconds: 4400),
  ),
  Exercise(
    id: 'hostel-04',
    text: 'I was wondering whether you had any local recommendations.',
    translation: 'Eu queria saber se você tem alguma recomendação local.',
    phonetic: '/aɪ wəz ˈwʌndərɪŋ ˈwɛðər ju hæd ˈɛni ˈloʊkəl ˌrɛkəmɛnˈdeɪʃənz/',
    context: 'Pedindo recomendação',
    focus: 'Reduza “I was” e destaque “local recommendations”.',
    expectedDuration: Duration(milliseconds: 4300),
  ),
  Exercise(
    id: 'hostel-05',
    text: 'My booking seems to be under a different name.',
    translation: 'Minha reserva parece estar em outro nome.',
    phonetic: '/maɪ ˈbʊkɪŋ simz tə bi ˈʌndər ə ˈdɪfrənt neɪm/',
    context: 'Resolvendo a reserva',
    focus: 'Ligue “seems to be” sem pausar entre as palavras.',
    expectedDuration: Duration(milliseconds: 3300),
  ),
  Exercise(
    id: 'hostel-06',
    text: 'Would you mind keeping an eye on my bag for a minute?',
    translation: 'Você se importaria de cuidar da minha bolsa por um minuto?',
    phonetic: '/wʊdʒə maɪnd ˈkipɪŋ ən aɪ ɑn maɪ bæɡ fər ə ˈmɪnɪt?/',
    context: 'Pedindo um favor',
    focus: 'Use o som conectado “wouldja” em “would you”.',
    expectedDuration: Duration(milliseconds: 3900),
  ),
  Exercise(
    id: 'hostel-07',
    text: "I didn't catch that. Could you say it again a little more slowly?",
    translation: 'Não entendi. Você poderia repetir um pouco mais devagar?',
    phonetic: '/aɪ ˈdɪdənt kætʃ ðæt. kʊdʒə seɪ ɪt əˈɡɛn ə ˈlɪtəl mɔr ˈsloʊli?/',
    context: 'Pedindo repetição',
    focus: 'Faça uma pausa curta depois de “that” e conecte “could you”.',
    expectedDuration: Duration(milliseconds: 4900),
  ),
  Exercise(
    id: 'hostel-08',
    text: 'The best part of traveling is hearing how people see the world.',
    translation:
        'A melhor parte de viajar é ouvir como as pessoas veem o mundo.',
    phonetic: '/ðə bɛst pɑrt əv ˈtrævəlɪŋ ɪz ˈhɪrɪŋ haʊ ˈpipəl si ðə wɜrld/',
    context: 'Compartilhando uma ideia',
    focus: 'Destaque “best part”, “people” e “world”.',
    expectedDuration: Duration(milliseconds: 4300),
  ),
  Exercise(
    id: 'hostel-09',
    text: 'I ended up staying longer because I really liked the atmosphere.',
    translation: 'Acabei ficando mais tempo porque gostei muito do ambiente.',
    phonetic:
        '/aɪ ˈɛndɪd ʌp ˈsteɪɪŋ ˈlɔŋɡər bɪˈkʌz aɪ ˈrɪli laɪkt ði ˈætməsfɪr/',
    context: 'Contando uma experiência',
    focus: 'Mantenha “ended up staying” fluido, sem três pausas.',
    expectedDuration: Duration(milliseconds: 4500),
  ),
  Exercise(
    id: 'hostel-10',
    text:
        "I'm trying to sound more natural, so please correct me if something sounds off.",
    translation:
        'Estou tentando soar mais natural, então me corrija se algo soar estranho.',
    phonetic:
        '/aɪm ˈtraɪɪŋ tə saʊnd mɔr ˈnætʃərəl, soʊ pliz kəˈrɛkt mi ɪf ˈsʌmθɪŋ saʊndz ɔf/',
    context: 'Pedindo feedback',
    focus: 'Reduza “trying to” e dê ênfase a “natural” e “sounds off”.',
    expectedDuration: Duration(milliseconds: 5000),
  ),
];

const Lesson hostelDemoLesson = Lesson(
  id: 'hostel-demo',
  topic: 'Conhecendo pessoas em um hostel',
  title: 'Viagens e vida social',
  level: 'Fluência avançada',
  exercises: hostelFluencyLesson,
);
