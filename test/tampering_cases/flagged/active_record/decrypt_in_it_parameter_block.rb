Person.first.then { ActiveRecord::Encryption::Encryptor.new.decrypt(it.ciphertext_for(:name)) }
