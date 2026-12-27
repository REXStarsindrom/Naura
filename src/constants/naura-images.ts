import { ImageSourcePropType } from 'react-native';

export const NauraImages = {
  emblem: require('@/assets/images/naura-emblem.png') as ImageSourcePropType,
  heroBasket: require('@/assets/images/hero-basket.jpg') as ImageSourcePropType,
  berasHero: require('@/assets/images/beras-hero.jpg') as ImageSourcePropType,
  beras: require('@/assets/images/beras.jpg') as ImageSourcePropType,
  telur: require('@/assets/images/telur.jpg') as ImageSourcePropType,
  minyak: require('@/assets/images/minyak.jpg') as ImageSourcePropType,
  gula: require('@/assets/images/gula.jpg') as ImageSourcePropType,
  tepung: require('@/assets/images/tepung.jpg') as ImageSourcePropType,
};

export function getProductImage(idOrName: string): ImageSourcePropType {
  const key = idOrName.toLowerCase();
  if (key.includes('telur')) return NauraImages.telur;
  if (key.includes('minyak')) return NauraImages.minyak;
  if (key.includes('gula')) return NauraImages.gula;
  if (key.includes('tepung')) return NauraImages.tepung;
  return NauraImages.beras;
}
