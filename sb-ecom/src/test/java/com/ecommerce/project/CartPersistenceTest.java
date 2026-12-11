package com.ecommerce.project;

import com.ecommerce.project.exceptions.APIException;
import com.ecommerce.project.model.Product;
import com.ecommerce.project.payload.CartDTO;
import com.ecommerce.project.repositories.ProductRepository;
import com.ecommerce.project.service.CartService;
import jakarta.persistence.EntityManager;
import jakarta.transaction.Transactional;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:cart_test;MODE=MySQL;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.datasource.driver-class-name=org.h2.Driver",
        "spring.jpa.database-platform=org.hibernate.dialect.H2Dialect",
        "spring.jpa.hibernate.ddl-auto=create-drop",
        "stripe.secret.key=sk_test_placeholder"
})
@Transactional
class CartPersistenceTest {
    @Autowired private CartService cartService;
    @Autowired private ProductRepository productRepository;
    @Autowired private EntityManager entityManager;

    private Long productId;

    @BeforeEach
    void setUp() {
        signInAs("user1");
        Product product = new Product();
        product.setProductName("Cart test product");
        product.setDescription("Product used for cart persistence checks");
        product.setQuantity(5);
        product.setPrice(10.0);
        product.setSpecialPrice(8.0);
        product.setDiscount(20.0);
        productId = productRepository.saveAndFlush(product).getProductId();
    }

    @AfterEach
    void clearAuthentication() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void cartChangesPersistAndDoNotChangeProductStock() {
        assertTrue(cartService.getCurrentCart().getProducts().isEmpty());

        CartDTO first = cartService.addToCurrentCart(productId, 1);
        assertNotNull(first.getCartId());
        assertEquals(1, first.getProducts().get(0).getQuantity());
        assertEquals(8.0, first.getTotalPrice());

        cartService.addToCurrentCart(productId, 1);
        entityManager.flush();
        entityManager.clear();
        CartDTO reloaded = cartService.getCurrentCart();
        assertEquals(1, reloaded.getProducts().size());
        assertEquals(2, reloaded.getProducts().get(0).getQuantity());
        assertEquals(16.0, reloaded.getTotalPrice());
        assertEquals(5, productRepository.findById(productId).orElseThrow().getQuantity());

        cartService.setCurrentCartQuantity(productId, 3);
        entityManager.flush();
        entityManager.clear();
        assertEquals(24.0, cartService.getCurrentCart().getTotalPrice());
        assertEquals(3, cartService.getCurrentCart().getProducts().get(0).getQuantity());

        cartService.removeFromCurrentCart(productId);
        entityManager.flush();
        entityManager.clear();
        assertTrue(cartService.getCurrentCart().getProducts().isEmpty());
        assertEquals(0.0, cartService.getCurrentCart().getTotalPrice());
    }

    @Test
    void rejectsInvalidQuantitiesAndKeepsExistingCart() {
        cartService.addToCurrentCart(productId, 4);
        assertThrows(APIException.class, () -> cartService.addToCurrentCart(productId, 2));
        assertThrows(APIException.class, () -> cartService.setCurrentCartQuantity(productId, 0));
        assertThrows(APIException.class, () -> cartService.addToCurrentCart(productId, null));
        assertEquals(4, cartService.getCurrentCart().getProducts().get(0).getQuantity());
        assertEquals(32.0, cartService.getCurrentCart().getTotalPrice());
    }

    @Test
    void usersCannotReadOrModifyAnotherUsersCart() {
        cartService.addToCurrentCart(productId, 2);
        entityManager.flush();
        signInAs("seller1");
        assertTrue(cartService.getCurrentCart().getProducts().isEmpty());
        assertThrows(APIException.class, () -> cartService.removeFromCurrentCart(productId));
        signInAs("user1");
        assertEquals(2, cartService.getCurrentCart().getProducts().get(0).getQuantity());
    }

    @Test
    void allowsReducingQuantityWhenStockHasDropped() {
        cartService.addToCurrentCart(productId, 4);
        Product product = productRepository.findById(productId).orElseThrow();
        product.setQuantity(2);
        productRepository.saveAndFlush(product);
        assertEquals(3, cartService.setCurrentCartQuantity(productId, 3).getProducts().get(0).getQuantity());
        assertEquals(2, cartService.setCurrentCartQuantity(productId, 2).getProducts().get(0).getQuantity());
        assertThrows(APIException.class, () -> cartService.setCurrentCartQuantity(productId, 3));
    }

    private void signInAs(String username) {
        SecurityContextHolder.getContext().setAuthentication(
                new UsernamePasswordAuthenticationToken(username, null));
    }
}
