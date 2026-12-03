import { lienWhatsapp } from './messages';

describe('lienWhatsapp', () => {
  it('ouvre la conversation du destinataire, sans « + », texte encodé', () => {
    expect(lienWhatsapp({ destinataire: '+226 70 00 00 01', texte: 'Votre code : 123 456 & merci' })).toBe(
      'https://wa.me/22670000001?text=Votre%20code%20%3A%20123%20456%20%26%20merci',
    );
  });
});
