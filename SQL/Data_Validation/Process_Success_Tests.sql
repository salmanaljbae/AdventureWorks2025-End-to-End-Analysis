SELECT TOP (10) *
FROM BI.vDim_Product;

SELECT TOP (10) *
FROM BI.vDim_Customer;

SELECT TOP (10) *
FROM BI.vFact_Sales;

SELECT TOP (10) *
FROM BI.vFact_SalesOrder;


SELECT COUNT(*)
FROM Sales.SalesOrderDetail;

SELECT COUNT(*)
FROM BI.vFact_Sales;

SELECT COUNT(*)
FROM Sales.Customer;

SELECT COUNT(*)
FROM BI.vDim_Customer;

SELECT ProductKey, COUNT(*)
FROM BI.vDim_Product
GROUP BY ProductKey
HAVING COUNT(*) > 1;

SELECT COUNT(*)
FROM Production.Product;

SELECT COUNT(*)
FROM BI.vDim_Product;

