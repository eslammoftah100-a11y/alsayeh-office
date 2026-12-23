/// قائمة قوالب الطلبات المدمجة. محرك القوالب كله داخل lib/forms ولا يعتمد على باقي التطبيق.
library;

import 'eta/clearance.dart';
import 'eta/dispute.dart';
import 'eta/settlement.dart';
import 'eta/field_visit.dart';
import 'eta/replacement.dart';
import 'eta/renew.dart';
import 'eta/data_change.dart';
import 'eta/legal_entities.dart';
import 'eta/natural_persons.dart';
import 'eta/appeal.dart';
import 'eta/cessation.dart';
import 'form_dsl.dart';

export 'form_dsl.dart';
export 'custom.dart';
export 'form_paint.dart' show FormStyle, renderForm, renderFormChecked, FormPages, FormRenderException, formPdfFromPages, formPixelPrint, lastFormRenderTries, formPdf, pngOf, formInputLimits, inputRule, FInputRule, isPlaceholderValue, fyEndOf;
export 'form_docx.dart' show formDocx;
export 'arabic_words.dart' show amountInWords;
export 'eta/appeal.dart' show kAppealFormTypes, kAppealTaxTypes;
export 'eta/cessation.dart' show kStopTypes;
export 'eta/dispute.dart' show disputeForm, kDisputeId, kDisputeTaxBoxes, kDisputeForums;
export 'form_demo.dart' show demoValues, demoText;

/// [lawNo] و[lawYear] رقم وسنة قانون إنهاء المنازعات (قابلان للتعديل من المالك/المدير).
List<FormDef> builtInForms({String lawNo = '152', String lawYear = '2026'}) => [disputeForm(lawNo: lawNo, lawYear: lawYear), formClearance, formSettlement, formFieldVisit, formReplacement, formRenew, formDataChange, formLegalEntities, formNaturalPersons, formAppeal, formCessation];
