"! Purchase Order Analyzer.
"!
"! Business rules used by every calculation in this class:
"! - Order value = quantity x unit price.
"! - Cancelled orders never count as procurement expenditure.
"! - A high-value order is a non-cancelled order above the threshold.
"! - All amounts are in INR. No currency conversion is performed.
"!
"! The orders are validated once in the constructor and then kept in a
"! private internal table, so callers cannot change them afterwards.
CLASS zcl_po_analyzer DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_purchase_order,
        po_id       TYPE string,
        vendor_id   TYPE string,
        vendor_name TYPE string,
        material    TYPE string,
        quantity    TYPE i,
        unit_price  TYPE decfloat34,
        order_date  TYPE d,
        status      TYPE string,
      END OF ty_purchase_order.

    " Standard table: keeps the orders in the order they were supplied.
    TYPES ty_purchase_orders TYPE STANDARD TABLE OF ty_purchase_order
      WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_vendor_total,
        vendor_id    TYPE string,
        vendor_name  TYPE string,
        order_count  TYPE i,
        total_amount TYPE decfloat34,
      END OF ty_vendor_total.

    " Sorted table: vendor totals come out ordered by vendor ID.
    TYPES ty_vendor_totals_sorted TYPE SORTED TABLE OF ty_vendor_total
      WITH UNIQUE KEY vendor_id.

    " Hashed table: used internally for fast vendor-wise aggregation.
    TYPES ty_vendor_totals_hashed TYPE HASHED TABLE OF ty_vendor_total
      WITH UNIQUE KEY vendor_id.

    " Hashed table: used internally for direct lookup by purchase order ID
    " and for rejecting duplicate purchase order IDs.
    TYPES ty_po_index TYPE HASHED TABLE OF ty_purchase_order
      WITH UNIQUE KEY po_id.

    TYPES:
      BEGIN OF ty_summary,
        total_orders      TYPE i,
        pending_count     TYPE i,
        delivered_count   TYPE i,
        cancelled_count   TYPE i,
        high_value_count  TYPE i,
        total_expenditure TYPE decfloat34,
        top_vendor_id     TYPE string,
        top_vendor_name   TYPE string,
        top_vendor_amount TYPE decfloat34,
      END OF ty_summary.

    CONSTANTS c_pending TYPE string VALUE 'Pending'.
    CONSTANTS c_delivered TYPE string VALUE 'Delivered'.
    CONSTANTS c_cancelled TYPE string VALUE 'Cancelled'.
    CONSTANTS c_high_value_limit TYPE decfloat34 VALUE '50000.00'.

    METHODS constructor
      IMPORTING
        orders TYPE ty_purchase_orders
      RAISING
        zcx_po_invalid_data.

    CLASS-METHODS calculate_order_value
      IMPORTING
        order         TYPE ty_purchase_order
      RETURNING
        VALUE(result) TYPE decfloat34
      RAISING
        zcx_po_invalid_data.

    METHODS get_all_orders
      RETURNING
        VALUE(result) TYPE ty_purchase_orders.

    METHODS get_total_expenditure
      RETURNING
        VALUE(result) TYPE decfloat34.

    METHODS get_orders_by_status
      IMPORTING
        status_filter TYPE string
      RETURNING
        VALUE(result) TYPE ty_purchase_orders
      RAISING
        zcx_po_invalid_data.

    METHODS get_pending_orders
      RETURNING
        VALUE(result) TYPE ty_purchase_orders
      RAISING
        zcx_po_invalid_data.

    METHODS get_delivered_orders
      RETURNING
        VALUE(result) TYPE ty_purchase_orders
      RAISING
        zcx_po_invalid_data.

    METHODS get_vendor_wise_expenditure
      RETURNING
        VALUE(result) TYPE ty_vendor_totals_sorted.

    METHODS get_high_value_orders
      IMPORTING
        threshold     TYPE decfloat34
      RETURNING
        VALUE(result) TYPE ty_purchase_orders
      RAISING
        zcx_po_invalid_data.

    METHODS get_top_vendor
      RETURNING
        VALUE(result) TYPE ty_vendor_total
      RAISING
        zcx_po_invalid_data.

    METHODS get_order_by_id
      IMPORTING
        po_id         TYPE string
      RETURNING
        VALUE(result) TYPE ty_purchase_order
      RAISING
        zcx_po_invalid_data.

    METHODS get_summary
      RETURNING
        VALUE(result) TYPE ty_summary
      RAISING
        zcx_po_invalid_data.

  PRIVATE SECTION.
    DATA mt_orders TYPE ty_purchase_orders.
    DATA mt_po_index TYPE ty_po_index.

    CLASS-METHODS validate_order
      IMPORTING
        order TYPE ty_purchase_order
      RAISING
        zcx_po_invalid_data.

    CLASS-METHODS validate_status
      IMPORTING
        status TYPE string
      RAISING
        zcx_po_invalid_data.

    METHODS count_by_status
      IMPORTING
        status_filter TYPE string
      RETURNING
        VALUE(result) TYPE i.
ENDCLASS.


CLASS zcl_po_analyzer IMPLEMENTATION.
  METHOD constructor.
    IF orders IS INITIAL.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message = 'At least one purchase order is required.'.
    ENDIF.

    LOOP AT orders INTO DATA(order).
      validate_order( order ).

      INSERT order INTO TABLE mt_po_index.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE zcx_po_invalid_data
          EXPORTING
            message = |Duplicate purchase order ID: { order-po_id }.|.
      ENDIF.
    ENDLOOP.

    mt_orders = orders.
  ENDMETHOD.

  METHOD calculate_order_value.
    validate_order( order ).
    result = order-quantity * order-unit_price.
  ENDMETHOD.

  METHOD get_all_orders.
    " Returning a copy protects the private table from outside changes.
    result = mt_orders.
  ENDMETHOD.

  METHOD get_total_expenditure.
    LOOP AT mt_orders INTO DATA(order)
        WHERE status <> c_cancelled.
      result += order-quantity * order-unit_price.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_orders_by_status.
    validate_status( status_filter ).

    LOOP AT mt_orders INTO DATA(order)
        WHERE status = status_filter.
      APPEND order TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_pending_orders.
    result = get_orders_by_status( c_pending ).
  ENDMETHOD.

  METHOD get_delivered_orders.
    result = get_orders_by_status( c_delivered ).
  ENDMETHOD.

  METHOD get_vendor_wise_expenditure.
    DATA vendor_totals_hashed TYPE ty_vendor_totals_hashed.

    LOOP AT mt_orders INTO DATA(order)
        WHERE status <> c_cancelled.
      READ TABLE vendor_totals_hashed
        ASSIGNING FIELD-SYMBOL(<vendor_total>)
        WITH TABLE KEY vendor_id = order-vendor_id.

      IF sy-subrc = 0.
        <vendor_total>-order_count += 1.
        <vendor_total>-total_amount += order-quantity * order-unit_price.
      ELSE.
        INSERT VALUE #(
          vendor_id    = order-vendor_id
          vendor_name  = order-vendor_name
          order_count  = 1
          total_amount = order-quantity * order-unit_price )
          INTO TABLE vendor_totals_hashed.
      ENDIF.
    ENDLOOP.

    " Copy into a sorted table so the result is ordered by vendor ID.
    LOOP AT vendor_totals_hashed INTO DATA(vendor_total).
      INSERT vendor_total INTO TABLE result.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_high_value_orders.
    IF threshold < 0.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message = 'High-value threshold cannot be negative.'.
    ENDIF.

    LOOP AT mt_orders INTO DATA(order)
        WHERE status <> c_cancelled.
      DATA(order_value) = order-quantity * order-unit_price.
      IF order_value > threshold.
        APPEND order TO result.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_top_vendor.
    DATA(vendor_totals) = get_vendor_wise_expenditure( ).

    IF vendor_totals IS INITIAL.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message = 'No non-cancelled purchase orders are available.'.
    ENDIF.

    LOOP AT vendor_totals INTO DATA(vendor_total).
      IF vendor_total-total_amount > result-total_amount.
        result = vendor_total.
      ENDIF.
    ENDLOOP.
  ENDMETHOD.

  METHOD get_order_by_id.
    READ TABLE mt_po_index INTO result
      WITH TABLE KEY po_id = po_id.

    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message = |Purchase order { po_id } was not found.|.
    ENDIF.
  ENDMETHOD.

  METHOD get_summary.
    result-total_orders = lines( mt_orders ).
    result-pending_count = count_by_status( c_pending ).
    result-delivered_count = count_by_status( c_delivered ).
    result-cancelled_count = count_by_status( c_cancelled ).
    result-total_expenditure = get_total_expenditure( ).
    result-high_value_count =
      lines( get_high_value_orders( c_high_value_limit ) ).

    DATA(vendor_totals) = get_vendor_wise_expenditure( ).
    IF vendor_totals IS NOT INITIAL.
      DATA(top_vendor) = get_top_vendor( ).
      result-top_vendor_id = top_vendor-vendor_id.
      result-top_vendor_name = top_vendor-vendor_name.
      result-top_vendor_amount = top_vendor-total_amount.
    ENDIF.
  ENDMETHOD.

  METHOD validate_order.
    IF order-po_id IS INITIAL
        OR order-vendor_id IS INITIAL
        OR order-vendor_name IS INITIAL
        OR order-material IS INITIAL.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message =
            'Purchase order ID, vendor and material are required.'.
    ENDIF.

    IF order-quantity <= 0.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message =
            |Quantity must be greater than zero for { order-po_id }.|.
    ENDIF.

    IF order-unit_price < 0.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message =
            |Unit price cannot be negative for { order-po_id }.|.
    ENDIF.

    IF order-order_date IS INITIAL.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message = |Order date is required for { order-po_id }.|.
    ENDIF.

    validate_status( order-status ).
  ENDMETHOD.

  METHOD validate_status.
    IF status <> c_pending
        AND status <> c_delivered
        AND status <> c_cancelled.
      RAISE EXCEPTION TYPE zcx_po_invalid_data
        EXPORTING
          message =
            |Invalid order status: { status }. | &&
            |Use Pending, Delivered or Cancelled.|.
    ENDIF.
  ENDMETHOD.

  METHOD count_by_status.
    LOOP AT mt_orders INTO DATA(order)
        WHERE status = status_filter.
      result += 1.
    ENDLOOP.
  ENDMETHOD.
ENDCLASS.
