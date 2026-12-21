"! Exception raised when purchase order data fails validation.
"! Keeping one project-specific exception makes error handling in the
"! demo class and in the ABAP Unit tests easy to read.
CLASS zcx_po_invalid_data DEFINITION
  PUBLIC
  FINAL
  INHERITING FROM cx_static_check
  CREATE PUBLIC.

  PUBLIC SECTION.
    DATA mv_message TYPE string READ-ONLY.

    METHODS constructor
      IMPORTING
        message  TYPE string
        previous TYPE REF TO cx_root OPTIONAL.

    METHODS get_text REDEFINITION.
ENDCLASS.


CLASS zcx_po_invalid_data IMPLEMENTATION.
  METHOD constructor.
    super->constructor( previous = previous ).
    mv_message = message.
  ENDMETHOD.

  METHOD get_text.
    result = mv_message.
  ENDMETHOD.
ENDCLASS.
