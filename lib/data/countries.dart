import '../models.dart';

/// Países de la primera versión. Los códigos son los que usa el BIS.
const countries = <Country>[
  Country(
    code: 'CO',
    name: 'Colombia',
    flag: '🇨🇴',
    centralBank: 'Banco de la República',
    rateName: 'Tasa de intervención',
    cpiAgency: 'DANE',
    cpiSchedule:
        'El DANE publica el IPC del mes anterior en los primeros días hábiles '
        'de cada mes (normalmente entre el 5 y el 10), a las 6:00 p. m.',
    rateSchedule:
        'La Junta Directiva decide la tasa en 8 reuniones al año (ene, mar, '
        'abr, jun, jul, sep, oct y dic). Anuncia al final de la reunión.',
  ),
  Country(
    code: 'US',
    name: 'Estados Unidos',
    flag: '🇺🇸',
    centralBank: 'Reserva Federal (Fed)',
    rateName: 'Tasa de fondos federales',
    cpiAgency: 'BLS',
    cpiSchedule:
        'La Oficina de Estadísticas Laborales (BLS) publica el CPI hacia '
        'mediados de cada mes, a las 8:30 a. m. hora de Washington.',
    rateSchedule:
        'El FOMC se reúne 8 veces al año; anuncia el segundo día de la '
        'reunión a las 2:00 p. m. hora de Washington.',
  ),
  Country(
    code: 'XM',
    name: 'Zona euro',
    flag: '🇪🇺',
    centralBank: 'Banco Central Europeo (BCE)',
    rateName: 'Tasa de depósito',
    cpiAgency: 'Eurostat',
    cpiSchedule:
        'Eurostat publica una estimación rápida el primer día hábil del mes '
        'siguiente y el dato definitivo hacia mediados de ese mes.',
    rateSchedule:
        'El BCE decide la tasa cada 6 semanas (8 veces al año) y la anuncia '
        'a las 2:15 p. m. hora de Fráncfort.',
  ),
  Country(
    code: 'MX',
    name: 'México',
    flag: '🇲🇽',
    centralBank: 'Banco de México',
    rateName: 'Tasa objetivo',
    cpiAgency: 'INEGI',
    cpiSchedule:
        'El INEGI publica la inflación mensual hacia el día 9 de cada mes y la '
        'de la primera quincena hacia el día 24.',
    rateSchedule:
        'Banxico anuncia 8 decisiones al año, los jueves a la 1:00 p. m. '
        'hora de Ciudad de México.',
  ),
  Country(
    code: 'BR',
    name: 'Brasil',
    flag: '🇧🇷',
    centralBank: 'Banco Central do Brasil',
    rateName: 'Tasa Selic',
    cpiAgency: 'IBGE',
    cpiSchedule:
        'El IBGE publica el IPCA hacia el día 10 de cada mes, a las 9:00 a. m. '
        'hora de Brasilia.',
    rateSchedule:
        'El Copom se reúne 8 veces al año y anuncia la Selic el miércoles, '
        'después de las 6:30 p. m. hora de Brasilia.',
  ),
  Country(
    code: 'CL',
    name: 'Chile',
    flag: '🇨🇱',
    centralBank: 'Banco Central de Chile',
    rateName: 'Tasa de política monetaria',
    cpiAgency: 'INE',
    cpiSchedule:
        'El INE publica el IPC el día 8 de cada mes (o el día hábil más '
        'cercano), a las 8:00 a. m.',
    rateSchedule:
        'El Consejo del Banco Central de Chile tiene 8 reuniones al año y '
        'anuncia la tasa a las 6:00 p. m. del último día de la reunión.',
  ),
  Country(
    code: 'PE',
    name: 'Perú',
    flag: '🇵🇪',
    centralBank: 'Banco Central de Reserva del Perú',
    rateName: 'Tasa de referencia',
    cpiAgency: 'INEI',
    cpiSchedule:
        'El INEI publica la inflación de Lima Metropolitana el primer día de '
        'cada mes.',
    rateSchedule:
        'El Directorio del BCRP decide la tasa una vez al mes, normalmente el '
        'segundo jueves, y la anuncia a las 7:00 p. m. hora de Lima.',
  ),
];

Country countryByCode(String code) =>
    countries.firstWhere((c) => c.code == code);
