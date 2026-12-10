import '../models.dart';

/// Países de la primera versión. Los códigos son los que usa el BIS.
const countries = <Country>[
  Country(
      code: 'CO',
      name: 'Colombia',
      flag: '🇨🇴',
      centralBank: 'Banco de la República',
      rateName: 'Tasa de intervención'),
  Country(
      code: 'US',
      name: 'Estados Unidos',
      flag: '🇺🇸',
      centralBank: 'Reserva Federal (Fed)',
      rateName: 'Tasa de fondos federales'),
  Country(
      code: 'XM',
      name: 'Zona euro',
      flag: '🇪🇺',
      centralBank: 'Banco Central Europeo (BCE)',
      rateName: 'Tasa de depósito'),
  Country(
      code: 'MX',
      name: 'México',
      flag: '🇲🇽',
      centralBank: 'Banco de México',
      rateName: 'Tasa objetivo'),
  Country(
      code: 'BR',
      name: 'Brasil',
      flag: '🇧🇷',
      centralBank: 'Banco Central do Brasil',
      rateName: 'Tasa Selic'),
  Country(
      code: 'CL',
      name: 'Chile',
      flag: '🇨🇱',
      centralBank: 'Banco Central de Chile',
      rateName: 'Tasa de política monetaria'),
  Country(
      code: 'PE',
      name: 'Perú',
      flag: '🇵🇪',
      centralBank: 'Banco Central de Reserva del Perú',
      rateName: 'Tasa de referencia'),
];

Country countryByCode(String code) =>
    countries.firstWhere((c) => c.code == code);
