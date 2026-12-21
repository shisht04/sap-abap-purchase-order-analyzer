# SAP ABAP Purchase Order Analyzer

A beginner-friendly SAP ABAP project that analyses purchase orders from a
simple procurement scenario. It calculates order values, total procurement
expenditure, vendor-wise expenditure, high-value orders, the vendor with the
highest expenditure, and a consolidated summary.

The project is written for SAP BTP ABAP Cloud style development in Eclipse
ADT. It uses an executable class implementing `IF_OO_ADT_CLASSRUN` for console
output. There is no Fiori app, no RAP model, no database table and no external
dependency.

> **Testing status:** This code was prepared without access to a real SAP
> ABAP runtime, so it is **untested on SAP**. The sample output in this
> repository is expected output calculated from the sample data, not a
> captured SAP console run. Activate and run it in your own ABAP system
> before claiming it as executed or tested.

## Features

- 10 realistic sample purchase orders in INR
- Purchase order ID, vendor ID and name, material, quantity, unit price,
  order date and status for every order
- Status values: `Pending`, `Delivered` and `Cancelled`
- Total value calculation for each purchase order
- Total procurement expenditure excluding cancelled orders
- Separate pending and delivered order lists
- Vendor-wise expenditure with order counts
- High-value orders above INR 50,000
- Vendor with the highest expenditure
- Consolidated procurement summary
- Input validation with a custom exception class
- ABAP Unit tests for the core calculation and validation methods

## Business rules

These rules are used consistently in the code, the expected output and the
unit tests:

1. Order value = quantity x unit price.
2. Cancelled orders never count as procurement expenditure.
3. Vendor-wise expenditure and top-vendor selection exclude cancelled
   orders.
4. A high-value order is a non-cancelled order with value strictly greater
   than INR 50,000.
5. All amounts are in INR. The project does not perform currency conversion,
   tax calculation or discount calculation.
6. If two vendors tie for highest expenditure, the first vendor in vendor ID
   order is returned.

## Architecture

```text
zcl_po_demo
  Creates 10 sample orders and prints the console output.
        |
        v
zcl_po_analyzer
  Validates the orders in its constructor, stores them privately,
  and provides all calculation and filtering methods.
        |
        v
zcx_po_invalid_data
  Custom exception raised for invalid purchase order data.

zcl_po_analyzer test classes
  ABAP Unit tests using a separate, smaller data set.
```

| File | Purpose |
| --- | --- |
| `src/zcl_po_analyzer.clas.abap` | Core types, validation and calculations |
| `src/zcl_po_demo.clas.abap` | Sample data and console output through `IF_OO_ADT_CLASSRUN` |
| `src/zcx_po_invalid_data.clas.abap` | Custom validation exception |
| `src/zcl_po_analyzer.clas.testclasses.abap` | ABAP Unit tests for the analyzer class |
| `docs/EXPECTED_OUTPUT.txt` | Clearly labelled expected sample output |

## ABAP concepts demonstrated

| Concept | Where it is used |
| --- | --- |
| Classes, methods and encapsulation | Private order table in `zcl_po_analyzer`, public methods for callers |
| Constructor | Orders are validated when the analyzer object is created |
| Structures | `ty_purchase_order`, `ty_vendor_total` and `ty_summary` |
| Standard internal table | Main order list, kept in supplied order |
| Sorted internal table | Vendor totals returned in vendor ID order |
| Hashed internal table | Vendor aggregation and direct lookup by purchase order ID |
| Work areas and field symbols | `LOOP ... INTO DATA(...)`, `READ TABLE ... ASSIGNING FIELD-SYMBOL(...)` |
| Inline declarations | `DATA(...)` declarations inside methods |
| `VALUE` expressions | Sample orders and new vendor-total rows |
| String templates | Console lines and validation messages |
| Constants | Status values and the INR 50,000 high-value limit |
| Exception handling | `zcx_po_invalid_data`, `TRY ... CATCH` in the demo |
| ABAP Unit | Tests for calculations, filtering, aggregation and validation |
| ABAP Cloud console output | `IF_OO_ADT_CLASSRUN` in `zcl_po_demo` |

## Expected result from the sample data

The full expected console output is in
[`docs/EXPECTED_OUTPUT.txt`](docs/EXPECTED_OUTPUT.txt). The key figures are:

- Total orders: 10
- Pending orders: 3
- Delivered orders: 5
- Cancelled orders: 2
- High-value orders: 6
- Total procurement expenditure: INR 1017000.00
- Top vendor: Nova Electronics, INR 557500.00

These figures exclude the two cancelled orders, including the cancelled
INR 192000.00 standing-desk order.

## How to run in Eclipse ADT

### Prerequisites

- Eclipse with ABAP Development Tools (ADT) installed
- Access to an SAP BTP ABAP Environment or another ABAP Cloud system where
  you are allowed to create development objects
- A development package you are allowed to use in that system

This repository does not include SAP system credentials or a paid service.
Use your own trial, college, employer or practice system.

### Step-by-step setup

1. Open Eclipse and switch to the **ABAP** perspective.
2. Create an **ABAP Cloud Project** and connect it to your ABAP system.
3. Create or select a development package for the project, for example a
   package reserved for your practice objects.
4. Create an ABAP class named `zcx_po_invalid_data`.
   Copy the code from `src/zcx_po_invalid_data.clas.abap` into it and
   activate the class.
5. Create an ABAP class named `zcl_po_analyzer`.
   Copy the code from `src/zcl_po_analyzer.clas.abap` into it and activate
   the class.
6. Open the **Test Classes** tab of `zcl_po_analyzer`.
   Copy the code from `src/zcl_po_analyzer.clas.testclasses.abap` into that
   tab and activate it.
7. Create an ABAP class named `zcl_po_demo`.
   Copy the code from `src/zcl_po_demo.clas.abap` into it and activate the
   class.
8. Right-click `zcl_po_demo` and choose
   **Run As -> ABAP Application (Console)**.
9. Compare the console output with `docs/EXPECTED_OUTPUT.txt`.
10. Right-click `zcl_po_analyzer` and choose
    **Run As -> ABAP Unit Test** to run the ABAP Unit tests.

Activate the classes in the order above. The analyzer depends on the
exception class, and the demo depends on the analyzer.

### If your system rejects the object names

Some systems require a specific customer namespace or package. If `Z...`
names are not allowed in your system, rename the three classes using the
namespace your system administrator has assigned, and update every reference
to the old names in the copied code before activating.

### Common issues

- **Class not found during activation:** activate
  `zcx_po_invalid_data` first, then `zcl_po_analyzer`, then `zcl_po_demo`.
- **No console run option:** confirm that `zcl_po_demo` implements
  `IF_OO_ADT_CLASSRUN` and that you are connected to an ABAP Cloud system in
  ADT.
- **Unused variable warning in the validation demo:** the invalid analyzer
  object is created only to show that the constructor rejects quantity 0.
  A warning about that variable is not the same as an activation error.
- **Output spacing differs slightly:** compare the values and section order.
  The expected output file is a calculated reference, not a screenshot or a
  captured SAP run.

## Limitations

- Sample data is created in memory. No SAP database table is read or updated.
- The project does not use standard SAP procurement tables or APIs.
- Status is stored as a string and validated against three constants. A
  production design could use a domain, a data element or an enumerated type.
- There is no tax, discount, delivery charge, approval workflow or currency
  conversion.
- The console output is for learning and demonstration. It is not a Fiori or
  RAP application.

## Possible next steps

- Read purchase orders from a custom database table or a released SAP API.
- Add date-range filtering.
- Add average order value per vendor.
- Replace the status string with a stronger typed design.
- Expose the summary through a simple RAP service after the core logic is
  understood.

## Resume bullets

Use these only after you have activated, run and understood the project in
your own SAP system:

- Developed a Purchase Order Analyzer in SAP ABAP for ABAP Cloud and Eclipse
  ADT using object-oriented programming, standard, sorted and hashed
  internal tables, `VALUE` expressions and exception handling to calculate
  vendor-wise procurement expenditure, high-value orders and summary metrics.
- Implemented purchase order validation and ABAP Unit tests covering
  order-value calculation, cancelled-order exclusion, vendor aggregation,
  top-vendor selection, duplicate IDs and invalid input handling.
