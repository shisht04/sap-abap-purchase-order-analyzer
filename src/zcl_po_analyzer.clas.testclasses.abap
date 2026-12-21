"! ABAP Unit tests for zcl_po_analyzer.
"!
"! In Eclipse ADT, add this code in the Test Classes tab of
"! zcl_po_analyzer, activate it, and run:
"! Run As -> ABAP Unit Test
"!
"! Test data is deliberately small so every expected value can be
"! checked by hand:
"! PO1: 10 x INR 1000  = INR 10000,  Delivered, V001
"! PO2:  2 x INR 60000 = INR 120000, Pending,   V002
"! PO3:  5 x INR 2000  = INR 10000,  Pending,   V001
"! PO4:  1 x INR 80000 = INR 80000,  Cancelled, V002 (excluded)
"! Total expenditure = INR 140000. Top vendor = V002.
CLASS ltcl_po_analyzer DEFINITION FINAL
  FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS create_sample_orders
      RETURNING
        VALUE(result) TYPE zcl_po_analyzer=>ty_purchase_orders.

    METHODS create_analyzer
      RETURNING
        VALUE(result) TYPE REF TO zcl_po_analyzer
      RAISING
        zcx_po_invalid_data.

    METHODS order_value_is_calculated
      FOR TESTING RAISING cx_static_check.
    METHODS total_excludes_cancelled
      FOR TESTING RAISING cx_static_check.
    METHODS pending_and_delivered_counts
      FOR TESTING RAISING cx_static_check.
    METHODS vendor_wise_totals
      FOR TESTING RAISING cx_static_check.
    METHODS high_value_excludes_cancelled
      FOR TESTING RAISING cx_static_check.
    METHODS top_vendor_is_highest
      FOR TESTING RAISING cx_static_check.
    METHODS invalid_quantity_rejected
      FOR TESTING RAISING cx_static_check.
    METHODS duplicate_po_id_rejected
      FOR TESTING RAISING cx_static_check.
    METHODS unknown_po_id_rejected
      FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_po_analyzer IMPLEMENTATION.
  METHOD create_sample_orders.
    result = VALUE #(
      ( po_id = 'PO1' vendor_id = 'V001' vendor_name = 'Alpha Traders'
        material = 'Wireless Mouse' quantity = 10
        unit_price = '1000.00' order_date = '20260101'
        status = zcl_po_analyzer=>c_delivered )
      ( po_id = 'PO2' vendor_id = 'V002' vendor_name = 'Beta Systems'
        material = 'Laptop' quantity = 2
        unit_price = '60000.00' order_date = '20260102'
        status = zcl_po_analyzer=>c_pending )
      ( po_id = 'PO3' vendor_id = 'V001' vendor_name = 'Alpha Traders'
        material = 'Keyboard' quantity = 5
        unit_price = '2000.00' order_date = '20260103'
        status = zcl_po_analyzer=>c_pending )
      ( po_id = 'PO4' vendor_id = 'V002' vendor_name = 'Beta Systems'
        material = 'Standing Desk' quantity = 1
        unit_price = '80000.00' order_date = '20260104'
        status = zcl_po_analyzer=>c_cancelled ) ).
  ENDMETHOD.

  METHOD create_analyzer.
    result = NEW zcl_po_analyzer( create_sample_orders( ) ).
  ENDMETHOD.

  METHOD order_value_is_calculated.
    DATA(order) = VALUE zcl_po_analyzer=>ty_purchase_order(
      po_id       = 'PO100'
      vendor_id   = 'V100'
      vendor_name = 'Test Vendor'
      material    = 'Test Material'
      quantity    = 3
      unit_price  = '1500.50'
      order_date  = '20260101'
      status      = zcl_po_analyzer=>c_pending ).

    cl_abap_unit_assert=>assert_equals(
      act = zcl_po_analyzer=>calculate_order_value( order )
      exp = CONV decfloat34( '4501.50' )
      msg = 'Order value should be quantity x unit price.' ).
  ENDMETHOD.

  METHOD total_excludes_cancelled.
    DATA(analyzer) = create_analyzer( ).

    cl_abap_unit_assert=>assert_equals(
      act = analyzer->get_total_expenditure( )
      exp = CONV decfloat34( '140000.00' )
      msg = 'Cancelled orders must not count as expenditure.' ).
  ENDMETHOD.

  METHOD pending_and_delivered_counts.
    DATA(analyzer) = create_analyzer( ).

    cl_abap_unit_assert=>assert_equals(
      act = lines( analyzer->get_pending_orders( ) )
      exp = 2
      msg = 'Two sample orders are pending.' ).

    cl_abap_unit_assert=>assert_equals(
      act = lines( analyzer->get_delivered_orders( ) )
      exp = 1
      msg = 'One sample order is delivered.' ).
  ENDMETHOD.

  METHOD vendor_wise_totals.
    DATA(analyzer) = create_analyzer( ).
    DATA(vendor_totals) = analyzer->get_vendor_wise_expenditure( ).

    READ TABLE vendor_totals INTO DATA(vendor_total)
      WITH TABLE KEY vendor_id = 'V001'.
    DATA(read_subrc) = sy-subrc.

    cl_abap_unit_assert=>assert_subrc(
      act = read_subrc
      exp = 0
      msg = 'Vendor V001 should exist in vendor totals.' ).

    cl_abap_unit_assert=>assert_equals(
      act = vendor_total-total_amount
      exp = CONV decfloat34( '20000.00' )
      msg = 'V001 total should be INR 10000 + INR 10000.' ).

    cl_abap_unit_assert=>assert_equals(
      act = vendor_total-order_count
      exp = 2
      msg = 'V001 should have two non-cancelled orders.' ).
  ENDMETHOD.

  METHOD high_value_excludes_cancelled.
    DATA(analyzer) = create_analyzer( ).
    DATA(high_value_orders) = analyzer->get_high_value_orders(
      zcl_po_analyzer=>c_high_value_limit ).

    cl_abap_unit_assert=>assert_equals(
      act = lines( high_value_orders )
      exp = 1
      msg = 'Only PO2 is high-value and non-cancelled.' ).

    cl_abap_unit_assert=>assert_equals(
      act = high_value_orders[ 1 ]-po_id
      exp = 'PO2'
      msg = 'The high-value order should be PO2.' ).
  ENDMETHOD.

  METHOD top_vendor_is_highest.
    DATA(analyzer) = create_analyzer( ).
    DATA(top_vendor) = analyzer->get_top_vendor( ).

    cl_abap_unit_assert=>assert_equals(
      act = top_vendor-vendor_id
      exp = 'V002'
      msg = 'Beta Systems should be the top vendor.' ).

    cl_abap_unit_assert=>assert_equals(
      act = top_vendor-total_amount
      exp = CONV decfloat34( '120000.00' )
      msg = 'Top vendor total should exclude the cancelled order.' ).
  ENDMETHOD.

  METHOD invalid_quantity_rejected.
    DATA(orders) = create_sample_orders( ).
    DATA(order) = orders[ 1 ].
    order-quantity = 0.
    MODIFY orders FROM order INDEX 1.

    TRY.
        DATA(analyzer) = NEW zcl_po_analyzer( orders ).
        cl_abap_unit_assert=>fail(
          msg = 'Quantity 0 should have been rejected.' ).
      CATCH zcx_po_invalid_data.
        " Expected: the constructor rejected the invalid order.
    ENDTRY.
  ENDMETHOD.

  METHOD duplicate_po_id_rejected.
    DATA(orders) = create_sample_orders( ).
    APPEND orders[ 1 ] TO orders.

    TRY.
        DATA(analyzer) = NEW zcl_po_analyzer( orders ).
        cl_abap_unit_assert=>fail(
          msg = 'Duplicate PO ID should have been rejected.' ).
      CATCH zcx_po_invalid_data.
        " Expected: duplicate PO IDs are not allowed.
    ENDTRY.
  ENDMETHOD.

  METHOD unknown_po_id_rejected.
    DATA(analyzer) = create_analyzer( ).

    TRY.
        DATA(order) = analyzer->get_order_by_id( 'PO404' ).
        cl_abap_unit_assert=>fail(
          msg = 'Unknown PO ID should have been rejected.' ).
      CATCH zcx_po_invalid_data.
        " Expected: PO404 does not exist in the sample data.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
