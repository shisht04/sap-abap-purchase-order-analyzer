"! Console demo for the Purchase Order Analyzer.
"!
"! Run this class in Eclipse ADT with:
"! Run As -> ABAP Application (Console)
"!
"! It builds 10 sample purchase orders in memory, prints the analysis,
"! and then shows one validation error being caught on purpose.
CLASS zcl_po_demo DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.

  PRIVATE SECTION.
    CLASS-METHODS create_sample_orders
      RETURNING
        VALUE(result) TYPE zcl_po_analyzer=>ty_purchase_orders.

    CLASS-METHODS format_amount
      IMPORTING
        amount        TYPE decfloat34
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS print_orders
      IMPORTING
        title  TYPE string
        orders TYPE zcl_po_analyzer=>ty_purchase_orders
        out    TYPE REF TO if_oo_adt_classrun_out.
ENDCLASS.


CLASS zcl_po_demo IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    TRY.
        DATA(analyzer) = NEW zcl_po_analyzer( create_sample_orders( ) ).

        out->write( 'Purchase Order Analyzer' ).
        out->write( 'Currency: INR' ).
        out->write( '' ).

        print_orders(
          title  = 'Pending Orders'
          orders = analyzer->get_pending_orders( )
          out    = out ).
        out->write( '' ).

        print_orders(
          title  = 'Delivered Orders'
          orders = analyzer->get_delivered_orders( )
          out    = out ).
        out->write( '' ).

        out->write(
          'Vendor-wise Expenditure (Cancelled Orders Excluded)' ).
        DATA(vendor_totals) = analyzer->get_vendor_wise_expenditure( ).
        LOOP AT vendor_totals INTO DATA(vendor_total).
          out->write(
            |{ vendor_total-vendor_id }: { vendor_total-vendor_name }, | &&
            |Orders: { vendor_total-order_count }, | &&
            |Total: { format_amount( vendor_total-total_amount ) }| ).
        ENDLOOP.
        out->write( '' ).

        DATA(high_value_orders) = analyzer->get_high_value_orders(
          zcl_po_analyzer=>c_high_value_limit ).
        print_orders(
          title  = |High-value Orders Above | &&
                   |{ format_amount(
                        zcl_po_analyzer=>c_high_value_limit ) } | &&
                   |(Cancelled Orders Excluded)|
          orders = high_value_orders
          out    = out ).
        out->write( '' ).

        DATA(top_vendor) = analyzer->get_top_vendor( ).
        out->write( 'Vendor with Highest Expenditure' ).
        out->write(
          |{ top_vendor-vendor_id }: { top_vendor-vendor_name }, | &&
          |Total: { format_amount( top_vendor-total_amount ) }| ).
        out->write( '' ).

        DATA(summary) = analyzer->get_summary( ).
        out->write( 'Procurement Summary' ).
        out->write( |Total Orders: { summary-total_orders }| ).
        out->write( |Pending Orders: { summary-pending_count }| ).
        out->write( |Delivered Orders: { summary-delivered_count }| ).
        out->write( |Cancelled Orders: { summary-cancelled_count }| ).
        out->write(
          |High-value Orders: { summary-high_value_count }| ).
        out->write(
          |Total Procurement Expenditure: | &&
          |{ format_amount( summary-total_expenditure ) }| ).
        out->write(
          |Top Vendor: { summary-top_vendor_name } | &&
          |({ format_amount( summary-top_vendor_amount ) })| ).
        out->write( '' ).

        out->write( 'Validation Demo' ).
        TRY.
            DATA(invalid_orders) =
              VALUE zcl_po_analyzer=>ty_purchase_orders(
                ( po_id       = 'PO9999'
                  vendor_id   = 'V999'
                  vendor_name = 'Demo Vendor'
                  material    = 'Demo Material'
                  quantity    = 0
                  unit_price  = '100.00'
                  order_date  = '20260205'
                  status      = zcl_po_analyzer=>c_pending ) ).

            " Quantity 0 is invalid, so the constructor must raise
            " zcx_po_invalid_data before this object can be used.
            DATA(invalid_analyzer) = NEW zcl_po_analyzer( invalid_orders ).
            out->write( 'Validation did not reject the invalid order.' ).
          CATCH zcx_po_invalid_data INTO DATA(validation_error).
            out->write(
              |Caught expected validation error: | &&
              |{ validation_error->get_text( ) }| ).
        ENDTRY.

      CATCH zcx_po_invalid_data INTO DATA(error).
        out->write( |Error: { error->get_text( ) }| ).
    ENDTRY.
  ENDMETHOD.

  METHOD create_sample_orders.
    result = VALUE #(
      ( po_id = 'PO1001' vendor_id = 'V001'
        vendor_name = 'TechParts India' material = 'Wireless Mouse'
        quantity = 50 unit_price = '1200.00' order_date = '20260105'
        status = zcl_po_analyzer=>c_delivered )
      ( po_id = 'PO1002' vendor_id = 'V002'
        vendor_name = 'Shree Industrial Supplies'
        material = 'Office Chair'
        quantity = 20 unit_price = '7500.00' order_date = '20260108'
        status = zcl_po_analyzer=>c_pending )
      ( po_id = 'PO1003' vendor_id = 'V003'
        vendor_name = 'Nova Electronics' material = 'Monitor 24 inch'
        quantity = 15 unit_price = '14500.00' order_date = '20260112'
        status = zcl_po_analyzer=>c_delivered )
      ( po_id = 'PO1004' vendor_id = 'V001'
        vendor_name = 'TechParts India' material = 'Mechanical Keyboard'
        quantity = 40 unit_price = '2800.00' order_date = '20260115'
        status = zcl_po_analyzer=>c_pending )
      ( po_id = 'PO1005' vendor_id = 'V004'
        vendor_name = 'GreenPack Solutions' material = 'Packaging Boxes'
        quantity = 500 unit_price = '45.00' order_date = '20260118'
        status = zcl_po_analyzer=>c_delivered )
      ( po_id = 'PO1006' vendor_id = 'V002'
        vendor_name = 'Shree Industrial Supplies'
        material = 'Printer Paper A4 Box'
        quantity = 100 unit_price = '350.00' order_date = '20260120'
        status = zcl_po_analyzer=>c_delivered )
      ( po_id = 'PO1007' vendor_id = 'V003'
        vendor_name = 'Nova Electronics' material = 'Laptop'
        quantity = 5 unit_price = '68000.00' order_date = '20260122'
        status = zcl_po_analyzer=>c_pending )
      ( po_id = 'PO1008' vendor_id = 'V004'
        vendor_name = 'GreenPack Solutions' material = 'Eco Carry Bags'
        quantity = 1000 unit_price = '18.00' order_date = '20260125'
        status = zcl_po_analyzer=>c_cancelled )
      ( po_id = 'PO1009' vendor_id = 'V001'
        vendor_name = 'TechParts India' material = 'USB-C Hub'
        quantity = 25 unit_price = '3200.00' order_date = '20260128'
        status = zcl_po_analyzer=>c_delivered )
      ( po_id = 'PO1010' vendor_id = 'V002'
        vendor_name = 'Shree Industrial Supplies'
        material = 'Standing Desk'
        quantity = 8 unit_price = '24000.00' order_date = '20260202'
        status = zcl_po_analyzer=>c_cancelled ) ).
  ENDMETHOD.

  METHOD format_amount.
    result = |INR { amount NUMBER = RAW DECIMALS = 2 }|.
  ENDMETHOD.

  METHOD print_orders.
    out->write( title ).

    IF orders IS INITIAL.
      out->write( 'No orders found.' ).
      RETURN.
    ENDIF.

    LOOP AT orders INTO DATA(order).
      DATA(order_value) = order-quantity * order-unit_price.
      out->write(
        |{ order-po_id }: { order-vendor_name }, { order-material }, | &&
        |Qty: { order-quantity }, | &&
        |Unit Price: { format_amount( order-unit_price ) }, | &&
        |Total: { format_amount( order_value ) }, | &&
        |Status: { order-status }, | &&
        |Date: { order-order_date DATE = ISO }| ).
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
