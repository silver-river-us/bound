class Inventory:
    def __init__(self, quantities):
        self._quantities = dict(quantities)

    def reserve(self, sku):
        if self._quantities.get(sku, 0) < 1:
            return False
        self._quantities[sku] -= 1
        return True
