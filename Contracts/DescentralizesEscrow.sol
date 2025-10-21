// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

contract DecentralizedEscrow {
    
    // ===================================
    //  VARIABLES DE ESTADO
    // ===================================
    
    // Roles de la transacción
    address payable public s_arbiter; // El tercero neutral que resuelve disputas
    address payable public s_seller;  // Quien provee el bien/servicio
    address payable public s_buyer;   // Quien deposita los fondos

    // Estado de la transacción
    uint256 public s_amount;             // Cantidad de ETH depositada
    bool public s_isDeposited = false;   // Indica si los fondos están en el contrato
    bool public s_itemReceived = false;  // Confirmación del comprador
    bool public s_deliveryConfirmed = false; // Confirmación del vendedor
    
    // ===================================
    //  MODIFICADORES
    // ===================================

    modifier onlyBuyer() {
        require(msg.sender == s_buyer, "Only the buyer can call this function.");
        _;
    }

    modifier onlySeller() {
        require(msg.sender == s_seller, "Only the seller can call this function.");
        _;
    }

    modifier onlyArbiter() {
        require(msg.sender == s_arbiter, "Only the arbiter can call this function.");
        _;
    }

    modifier fundsDeposited() {
        require(s_isDeposited, "Funds have not been deposited yet.");
        _;
    }

    // ===================================
    //  CONSTRUCTOR
    // ===================================

    constructor(address payable _arbiter, address payable _seller) payable {
        // Quien despliega el contrato es el comprador.
        s_buyer = payable(msg.sender);
        s_seller = _seller;
        s_arbiter = _arbiter;
        s_amount = msg.value;

        // Si se envió ETH en el despliegue, la bandera se pone en true.
        if (msg.value > 0) {
            s_isDeposited = true;
        }
    }
    
    // ===================================
    //  FLUJO DE PAGO Y CONFIRMACIÓN (Ruta Feliz)
    // ===================================

    /// @notice Permite al comprador confirmar que el artículo/servicio fue recibido.
    function confirmReceipt() public onlyBuyer fundsDeposited {
        s_itemReceived = true;
        
        // Si ambas partes confirman, liberar fondos.
        if (s_deliveryConfirmed) {
            _releaseFundsToSeller();
        }
    }
    
    /// @notice Permite al vendedor confirmar que el artículo/servicio fue entregado/enviado.
    function confirmDelivery() public onlySeller fundsDeposited {
        s_deliveryConfirmed = true;
        
        // Si ambas partes confirman, liberar fondos.
        if (s_itemReceived) {
            _releaseFundsToSeller();
        }
    }

    /// @notice Transfiere el total del Ether al vendedor y finaliza el contrato.
    function _releaseFundsToSeller() private {
        uint256 amountToPay = address(this).balance;
        
        // Transferencia segura al vendedor
        (bool success, ) = s_seller.call{value: amountToPay}("");
        require(success, "ETH transfer to seller failed");
        
        // Marcar como no depositado para evitar múltiples pagos
        s_isDeposited = false;
    }
    
    // ===================================
    //  RESOLUCIÓN DE DISPUTAS (Ruta Infeliz)
    // ===================================

    /// @notice Resuelve una disputa devolviendo el ETH al comprador o al vendedor.
    function resolveDispute(address payable winner) public onlyArbiter fundsDeposited {
        uint256 amountToPay = address(this).balance;
        
        // 1. Asegurar que el ganador sea una de las partes.
        require(winner == s_buyer || winner == s_seller, "Winner must be buyer or seller.");
        
        // 2. Transferir los fondos a la parte ganadora.
        (bool success, ) = winner.call{value: amountToPay}("");
        require(success, "Dispute resolution transfer failed");
        
        // 3. Finalizar el fideicomiso.
        s_isDeposited = false;
    }
    
    /// @notice Devuelve el balance del contrato (para referencia, no es una función de pago)
    function getBalance() public view returns (uint256) {
        return address(this).balance;
    }
}