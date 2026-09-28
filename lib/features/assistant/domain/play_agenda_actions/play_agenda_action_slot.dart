/// CAMADA 2 — which field of the pending Agenda event the DJ is asking for.
///
/// The flow asks one field at a time, so an answer that brings a *bare* value
/// (a time, a date, a name) belongs to the field that was just asked. Without
/// this, `9:30` answering "E o horário de término?" would be read as a new
/// start and would silently overwrite the start the user had already informed.
enum PlayAgendaActionSlot { title, day, start, end }
