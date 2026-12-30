package dev.licaza.itacatl.seed;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.io.Resource;

// Off by default, so production never gets sample data by accident; the local profile and demo
// deploys (D-010) enable it
@Configuration
@ConditionalOnProperty(name = "itacatl.seed.enabled", havingValue = "true")
public class SeedConfig {

  @Bean
  ApplicationRunner marketplaceSeedRunner(
      MarketplaceSeeder seeder,
      @Value("${itacatl.seed.file}") Resource file,
      // No default: a deployment that enables the seed must choose the demo password
      @Value("${itacatl.seed.user-password:}") String userPassword) {
    // The seeder opens each business's tenant scope itself
    return args -> seeder.seed(file, userPassword);
  }
}
