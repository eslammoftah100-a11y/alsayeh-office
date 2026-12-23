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
import 'form_dsl.dart';

export 'form_dsl.dart';

List<FormDef> builtInForms() => [disputeForm(), formClearance, formSettlement, formFieldVisit, formReplacement, formRenew, formDataChange, formLegalEntities, formNaturalPersons, formAppeal];
