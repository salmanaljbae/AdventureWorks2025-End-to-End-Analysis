/* ============================================================================
   AdventureWorks2025 -> Star Schema Views (Sales + Production + Person scope)
   v2 - Revised after review feedback:
     - Address selection now driven by AddressType.Name (business meaning),
       not by the raw numeric AddressTypeID.
     - Email / Phone removed from Dim_Customer (not needed for an analytical
       dashboard; add back only if a real drill-through requirement exists).
     - FirstName/LastName merged into a single FullName column.
     - EstimatedGrossMargin removed from the fact view; keep only the raw
       component (EstimatedUnitCost) and compute Margin as a DAX measure.
     - Key columns renamed to consistently end with "Key".
   Grain   : Fact_Sales = one row per Sales Order Line (Sales.SalesOrderDetail)
             Fact_SalesOrder = one row per Sales Order header (optional, see notes)
   ============================================================================ */

USE [AdventureWorks2025];
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'BI')
    EXEC('CREATE SCHEMA BI');
GO

/* ----------------------------------------------------------------------------
   1) DIM_PRODUCT  (grain: one row per ProductID)
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vDim_Product
AS
SELECT
    p.ProductID                    AS ProductKey,
    p.Name                          AS ProductName,
    p.ProductNumber,
    p.Color,
    p.Size,
    p.Weight,
    p.StandardCost                  AS CurrentStandardCost,
    p.ListPrice                     AS CurrentListPrice,
    CASE p.ProductLine
        WHEN 'R' THEN 'Road' WHEN 'M' THEN 'Mountain'
        WHEN 'T' THEN 'Touring' WHEN 'S' THEN 'Standard'
        ELSE 'N/A' END              AS ProductLine,
    CASE p.Class
        WHEN 'H' THEN 'High' WHEN 'M' THEN 'Medium' WHEN 'L' THEN 'Low'
        ELSE 'N/A' END              AS ProductClass,
    CASE p.Style
        WHEN 'W' THEN 'Women' WHEN 'M' THEN 'Men' WHEN 'U' THEN 'Universal'
        ELSE 'N/A' END              AS ProductStyle,
    pm.Name                         AS ProductModel,
    psc.Name                        AS SubcategoryName,
    pc.Name                         AS CategoryName,
    p.SellStartDate,
    p.SellEndDate,
    p.DiscontinuedDate,
    CASE WHEN p.DiscontinuedDate IS NOT NULL THEN 0
         WHEN p.SellEndDate IS NOT NULL AND p.SellEndDate < GETDATE() THEN 0
         ELSE 1 END                 AS IsActiveProduct,
    CASE WHEN p.FinishedGoodsFlag = 1 THEN 'Yes' ELSE 'No' END AS IsSalableItem
FROM Production.Product p
LEFT JOIN Production.ProductSubcategory psc ON p.ProductSubcategoryID = psc.ProductSubcategoryID
LEFT JOIN Production.ProductCategory     pc  ON psc.ProductCategoryID  = pc.ProductCategoryID
LEFT JOIN Production.ProductModel        pm  ON p.ProductModelID       = pm.ProductModelID;
GO

/* ----------------------------------------------------------------------------
   2) DIM_CUSTOMER  (grain: one row per CustomerID)
   Address rule: prefer 'Main Office'/'Home', then 'Shipping', then 'Billing',
   then anything else - matched by the TEXT NAME in Person.AddressType, not
   by the raw AddressTypeID number (which is not stable across entities).
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vDim_Customer
AS
SELECT
    c.CustomerID                    AS CustomerKey,
    CASE WHEN c.StoreID IS NOT NULL THEN 'Reseller' ELSE 'Individual' END AS CustomerType,
    COALESCE(s.Name, LTRIM(RTRIM(CONCAT(per.FirstName, ' ', per.LastName)))) AS FullName,
    addr.City,
    sp.Name                          AS StateProvinceName,
    cr.Name                          AS CountryRegionName,
    addr.PostalCode,
    c.TerritoryID                    AS HomeTerritoryKey
FROM Sales.Customer c
LEFT JOIN Person.Person per ON per.BusinessEntityID = c.PersonID
LEFT JOIN Sales.Store   s   ON s.BusinessEntityID   = c.StoreID
OUTER APPLY (
    SELECT TOP 1 a.City, a.PostalCode, a.StateProvinceID
    FROM Person.BusinessEntityAddress bea
    JOIN Person.Address     a  ON a.AddressID = bea.AddressID
    JOIN Person.AddressType at ON at.AddressTypeID = bea.AddressTypeID
    WHERE bea.BusinessEntityID = COALESCE(c.StoreID, c.PersonID)
    ORDER BY
        CASE at.Name
            WHEN 'Main Office' THEN 1
            WHEN 'Home'        THEN 1
            WHEN 'Shipping'    THEN 2
            WHEN 'Billing'     THEN 3
            ELSE 4
        END,
        bea.AddressID
) addr
LEFT JOIN Person.StateProvince sp ON sp.StateProvinceID = addr.StateProvinceID
LEFT JOIN Person.CountryRegion cr ON cr.CountryRegionCode = sp.CountryRegionCode;
GO
/*
   OPTIONAL - only add if a real business need appears (e.g. a "contact list"
   drill-through page). Otherwise leave the model lean:

   ,em.EmailAddress
   ,ph.PhoneNumber
   ...
   OUTER APPLY (SELECT TOP 1 EmailAddress FROM Person.EmailAddress e
                WHERE e.BusinessEntityID = c.PersonID ORDER BY EmailAddressID) em
   OUTER APPLY (SELECT TOP 1 PhoneNumber FROM Person.PersonPhone pp
                WHERE pp.BusinessEntityID = c.PersonID) ph
*/

/* ----------------------------------------------------------------------------
   3) DIM_SALESTERRITORY
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vDim_SalesTerritory
AS
SELECT
    st.TerritoryID       AS TerritoryKey,
    st.Name               AS TerritoryName,
    st.[Group]            AS TerritoryGroup,
    cr.Name                AS CountryRegionName,
    st.CountryRegionCode
FROM Sales.SalesTerritory st
LEFT JOIN Person.CountryRegion cr ON cr.CountryRegionCode = st.CountryRegionCode;
GO

/* ----------------------------------------------------------------------------
   4) DIM_SALESPERSON
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vDim_SalesPerson
AS
SELECT
    sp.BusinessEntityID              AS SalesPersonKey,
    CONCAT(per.FirstName, ' ', per.LastName) AS FullName,
    sp.TerritoryID                    AS TerritoryKey,
    sp.SalesQuota,
    sp.Bonus,
    sp.CommissionPct,
    sp.SalesYTD,
    sp.SalesLastYear
FROM Sales.SalesPerson sp
JOIN Person.Person per ON per.BusinessEntityID = sp.BusinessEntityID;
GO

/* ----------------------------------------------------------------------------
   5) DIM_PROMOTION  (OPTIONAL - low priority, see discussion notes)
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vDim_Promotion
AS
SELECT
    so.SpecialOfferID    AS PromotionKey,
    so.Description,
    so.DiscountPct,
    so.Type,
    so.Category,
    so.StartDate,
    so.EndDate,
    so.MinQty,
    so.MaxQty
FROM Sales.SpecialOffer so;
GO

/* ----------------------------------------------------------------------------
   6) FACT_SALES  (grain: one row per SalesOrderDetail line)
   - EstimatedUnitCost still resolved in SQL via dbo.ufnGetProductStandardCost
     (point-in-time cost lookup against Production.ProductCostHistory) -
     this genuinely needs to happen at the SQL/ETL layer.
   - Margin itself is NOT pre-calculated here anymore: build it in DAX as
     Margin = SUM(LineTotal) - SUM(OrderQty * EstimatedUnitCost)
     so it stays correct under any filter/slicer context.
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vFact_Sales
AS
SELECT
    sod.SalesOrderDetailID             AS SalesOrderDetailKey,
    sod.SalesOrderID                   AS SalesOrderKey,
    soh.OrderDate,
    soh.DueDate,
    soh.ShipDate,
    sod.ProductID                      AS ProductKey,
    soh.CustomerID                     AS CustomerKey,
    soh.TerritoryID                    AS TerritoryKey,
    soh.SalesPersonID                  AS SalesPersonKey,
    sod.SpecialOfferID                 AS PromotionKey,
    sod.OrderQty,
    sod.UnitPrice,
    sod.UnitPriceDiscount,
    sod.LineTotal,
    dbo.ufnGetProductStandardCost(sod.ProductID, soh.OrderDate) AS EstimatedUnitCost,
    soh.OnlineOrderFlag,
    soh.Status,
    dbo.ufnGetSalesOrderStatusText(soh.Status) AS OrderStatusText
FROM Sales.SalesOrderDetail sod
JOIN Sales.SalesOrderHeader soh ON soh.SalesOrderID = sod.SalesOrderID;
GO

/* ----------------------------------------------------------------------------
   7) FACT_SALESORDER  (OPTIONAL, grain: one row per Sales Order header)
   Value added: header-only amounts (TaxAmt, Freight, TotalDue) live ONE
   TIME per order. Putting them on vFact_Sales instead would repeat them on
   every line of a multi-line order and inflate SUM() results.
   Example: Freight = $10 on an order with 3 lines -> stored at line grain,
   SUM(Freight) would return $30 instead of $10. This view avoids that.
   NOTE: no relationship is required between this table and vFact_Sales in
   Power BI - both connect naturally through the shared dimensions
   (Customer, Territory, SalesPerson, Date). SalesOrderKey exists in both
   simply as a shared business identifier (degenerate dimension).
---------------------------------------------------------------------------- */
CREATE OR ALTER VIEW BI.vFact_SalesOrder
AS
SELECT
    soh.SalesOrderID          AS SalesOrderKey,
    soh.OrderDate,
    soh.CustomerID             AS CustomerKey,
    soh.TerritoryID            AS TerritoryKey,
    soh.SalesPersonID          AS SalesPersonKey,
    soh.SubTotal,
    soh.TaxAmt,
    soh.Freight,
    soh.TotalDue,
    soh.OnlineOrderFlag,
    soh.Status,
    dbo.ufnGetSalesOrderStatusText(soh.Status) AS OrderStatusText
FROM Sales.SalesOrderHeader soh;
GO

/* ----------------------------------------------------------------------------
   Quick sanity checks (run manually)
---------------------------------------------------------------------------- */
-- SELECT CustomerType, COUNT(*) FROM BI.vDim_Customer GROUP BY CustomerType;
-- SELECT TOP 20 * FROM BI.vFact_Sales ORDER BY OrderDate DESC;
-- SELECT COUNT(DISTINCT SalesOrderKey) AS OrderCount, SUM(LineTotal) AS Revenue FROM BI.vFact_Sales;
-- SELECT SUM(Freight) FROM BI.vFact_SalesOrder;