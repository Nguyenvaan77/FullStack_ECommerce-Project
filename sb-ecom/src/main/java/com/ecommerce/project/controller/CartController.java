package com.ecommerce.project.controller;

import com.ecommerce.project.payload.CartDTO;
import com.ecommerce.project.payload.CartItemDTO;
import com.ecommerce.project.service.CartService;
import com.ecommerce.project.util.AuthUtil;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api")
public class CartController {

    @Autowired
    private AuthUtil authUtil;

    @Autowired
    private CartService cartService;

    @GetMapping("/cart")
    public ResponseEntity<CartDTO> getCurrentCart() {
        return ResponseEntity.ok(cartService.getCurrentCart());
    }

    @PostMapping("/cart/items/{productId}")
    public ResponseEntity<CartDTO> addToCurrentCart(@PathVariable Long productId,
                                                     @RequestBody CartItemDTO request) {
        return ResponseEntity.ok(cartService.addToCurrentCart(productId, request.getQuantity()));
    }

    @PutMapping("/cart/items/{productId}")
    public ResponseEntity<CartDTO> setCurrentCartQuantity(@PathVariable Long productId,
                                                          @RequestBody CartItemDTO request) {
        return ResponseEntity.ok(cartService.setCurrentCartQuantity(productId, request.getQuantity()));
    }

    @DeleteMapping("/cart/items/{productId}")
    public ResponseEntity<CartDTO> removeFromCurrentCart(@PathVariable Long productId) {
        return ResponseEntity.ok(cartService.removeFromCurrentCart(productId));
    }

    @PostMapping("/cart/create")
    public ResponseEntity<String> createOrUpdateCart(@RequestBody List<CartItemDTO> cartItems){
        String response = cartService.createOrUpdateCartWithItems(cartItems);
        return new ResponseEntity<>(response, HttpStatus.CREATED);
    }

    @PostMapping("/carts/products/{productId}/quantity/{quantity}")
    public ResponseEntity<CartDTO> addProductToCart(@PathVariable Long productId,
                                                    @PathVariable Integer quantity){
        CartDTO cartDTO = cartService.addProductToCart(productId, quantity);
        return new ResponseEntity<CartDTO>(cartDTO, HttpStatus.CREATED);
    }

    @GetMapping("/carts")
    public ResponseEntity<List<CartDTO>> getCarts() {
        List<CartDTO> cartDTOs = cartService.getAllCarts();
        return new ResponseEntity<List<CartDTO>>(cartDTOs, HttpStatus.FOUND);
    }

    @GetMapping("/carts/users/cart")
    public ResponseEntity<CartDTO> getCartById(){
        return ResponseEntity.ok(cartService.getCurrentCart());
    }

    @PutMapping("/cart/products/{productId}/quantity/{operation}")
    public ResponseEntity<CartDTO> updateCartProduct(@PathVariable Long productId,
                                                     @PathVariable String operation) {

        CartDTO cartDTO = cartService.updateProductQuantityInCart(productId,
                operation.equalsIgnoreCase("delete") ? -1 : 1);

        return new ResponseEntity<CartDTO>(cartDTO, HttpStatus.OK);
    }

    @DeleteMapping("/carts/{cartId}/product/{productId}")
    public ResponseEntity<String> deleteProductFromCart(@PathVariable Long cartId,
                                                        @PathVariable Long productId) {
        cartService.getCart(authUtil.loggedInEmail(), cartId);
        String status = cartService.deleteProductFromCart(cartId, productId);

        return new ResponseEntity<String>(status, HttpStatus.OK);
    }
}
