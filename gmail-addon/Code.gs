/**
 * Isolated feasibility probe. No API connection, persistence, mailbox search,
 * logs, message rendering, or OAuth token export belongs in this project.
 */
var RAW_POC_MAX_BYTES_ = 5 * 1024 * 1024;

/** Contextual trigger: building the card must not read the open message. */
function onGmailMessageOpen(event) {
  return rawPocCard_(null, null);
}

/** This callback is reachable only through the user's explicit card action. */
function testCurrentMessageRaw(event) {
  var gmail = event && event.gmail;
  if (!gmail || typeof gmail.accessToken !== 'string' || !gmail.accessToken ||
      typeof gmail.messageId !== 'string' || !gmail.messageId ||
      gmail.messageId.length > 256 || gmail.accessToken.length > 10000) {
    return rawPocResponse_(null, 'NO_GMAIL_CONTEXT');
  }

  var stats;
  var failure = null;
  try {
    // This is the short-lived current-message event token, not a general token.
    GmailApp.setCurrentMessageAccessToken(gmail.accessToken);
    // Never accept a message ID from action parameters, links, or form input.
    var message = GmailApp.getMessageById(gmail.messageId);
    var raw = message.getRawContent();
    if (typeof raw !== 'string' || raw.length === 0) {
      failure = 'RAW_UNAVAILABLE';
    } else if (raw.length > RAW_POC_MAX_BYTES_) {
      failure = 'RAW_TOO_LARGE';
    } else {
      var byteCount = Utilities.newBlob(raw).getBytes().length;
      if (byteCount > RAW_POC_MAX_BYTES_) {
        failure = 'RAW_TOO_LARGE';
      } else {
        var headerEnd = raw.search(/\r?\n\r?\n/);
        var headers = raw.slice(0, headerEnd < 0 ? 64000 : Math.min(headerEnd, 64000));
        stats = {
          byteCount: byteCount,
          hasMime: /^(?:MIME-Version|Content-Type):/im.test(headers),
          hasHTML: /^Content-Type:[\t ]*text\/html(?:[\t ;\r\n]|$)/im.test(raw)
        };
      }
    }
  } catch (ignored) {
    // Platform errors can contain IDs or message data. Never reflect or log them.
    failure = 'RAW_READ_FAILED';
  }
  return rawPocResponse_(stats || null, failure);
}

function rawPocResponse_(stats, failure) {
  return CardService.newActionResponseBuilder()
    .setNavigation(CardService.newNavigation().updateCard(rawPocCard_(stats, failure)))
    .build();
}

function rawPocCard_(stats, failure) {
  var section = CardService.newCardSection();
  if (stats) {
    // These are the only values derived from the email that leave the callback.
    section.addWidget(CardService.newTextParagraph().setText(
      'byteCount: ' + stats.byteCount + '<br>' +
      'hasMime: ' + stats.hasMime + '<br>' +
      'hasHTML: ' + stats.hasHTML));
  } else if (failure) {
    section.addWidget(CardService.newTextParagraph().setText(failure));
  } else {
    section.addWidget(CardService.newTextParagraph().setText(
      'Pulsa el botón para probar el acceso al original del mensaje abierto. ' +
      'La prueba solo muestra tamaño y presencia de MIME/HTML.'));
  }
  section.addWidget(CardService.newTextParagraph().setText(
    'Leeremos el original de este mensaje solo para esta prueba, sin analizarlo, ' +
    'guardarlo ni enviarlo a nuestra API/IA.'));
  section.addWidget(CardService.newTextButton()
    .setText('Probar RAW del mensaje abierto')
    .setOnClickAction(CardService.newAction().setFunctionName('testCurrentMessageRaw')));
  return CardService.newCardBuilder()
    .setHeader(CardService.newCardHeader().setTitle('AI Scam Shield · prueba RAW'))
    .addSection(section)
    .build();
}
