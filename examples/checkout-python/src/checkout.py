from inventory import Inventory


def checkout(stock: Inventory, sku: str) -> str:
    return "confirmed" if stock.reserve(sku) else "unavailable"


if __name__ == "__main__":
    stock = Inventory({"mug": 1})
    print(checkout(stock, "mug"))
    print(checkout(stock, "mug"))
